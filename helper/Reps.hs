{-# LANGUAGE CPP #-}
{-# LANGUAGE LambdaCase #-}
-- | How GHC holds values at run time, and which arguments of a type are written by users.
module Reps (kindReps, isUnlifted, repCode, repsOf, argReps, hasNoCode, isBasicKind, visible, ordered) where

import Data.List (partition)
import Data.Word

import GHC.Builtin.Names (gHC_PRIM)
import GHC.Builtin.Types (boxedRepDataConTyCon, constraintKindTyCon, liftedTypeKindTyCon)
import GHC.Core (isCompulsoryUnfolding)
import GHC.Core.FamInstEnv
import GHC.Core.Reduction (Reduction (..))
import GHC.Core.TyCo.Rep
import GHC.Core.TyCon
import GHC.Core.Type
import GHC.Types.Id (Id, realIdUnfolding)
import GHC.Types.Name (nameModule_maybe)
import GHC.Types.RepType
import GHC.Types.Var (varName)

import Compat (isLiftedRep, liftedRep)

repCode :: PrimRep -> Word32
repCode = \case
#if !MIN_VERSION_GLASGOW_HASKELL(9,9,0,0)
  VoidRep -> 10
#endif
  Int8Rep -> 2; Int16Rep -> 3; Int32Rep -> 4
  Word8Rep -> 5; Word16Rep -> 6; Word32Rep -> 7
  Int64Rep -> 1; IntRep -> 1; Word64Rep -> 1; WordRep -> 1; AddrRep -> 1
  DoubleRep -> 8; FloatRep -> 9
  VecRep _ _ -> 11
  _ -> 0

-- | The representation a kind gives its types; nothing when a variable decides it. (GHC's own
-- function stops the program at a variable inside a tuple's representation.)
kindReps :: Kind -> Maybe [PrimRep]
kindReps k = case sORTKind_maybe k of
  Just (_, r) | known r -> runtimeRepPrimRep_maybe r
              | Just (tc, _) <- splitTyConApp_maybe r, tc == boxedRepDataConTyCon -> Just [liftedRep]
  _ -> Nothing
  where
    known r | Just r' <- coreView r = known r'
    known (TyConApp tc args) = not (isTypeFamilyTyCon tc) && all known args
    known _ = False

-- | Whether values of a kind are always evaluated.
isUnlifted :: Kind -> Bool
isUnlifted k = case kindReps k of
  Just [r] -> not (isLiftedRep r)
  Just _ -> True
  Nothing -> False

-- | One code per register-sized piece of a value; a zero-width value has the single code 10.
repsOf :: Type -> [Word32]
repsOf t = case kindReps (typeKind t) of
  Just [] -> [10]
  Just rs -> map repCode rs
  Nothing -> [11]

-- | The codes of a function's first @n@ arguments, looking through newtypes and type families as
-- GHC does when it decides an arity.
argReps :: FamInstEnvs -> Int -> Type -> [Word32]
argReps envs = go (100 :: Int)
  where
    go fuel n t
      | n <= 0 = []
      | otherwise = case t of
          ForAllTy _ r -> go fuel n r
          FunTy { ft_arg = a, ft_res = r } -> repsOf a ++ go fuel (n - 1) r
          CastTy r _ -> go fuel n r
          _ | Just r <- coreView t -> go fuel n r
            | fuel > 0, Just (Reduction _ r) <- topNormaliseType_maybe envs t -> go (fuel - 1) n r
            | otherwise -> replicate n 11

-- | Whether GHC always replaces the function by its definition: nothing usable is compiled for it.
hasNoCode :: Id -> Bool
hasNoCode x = nameModule_maybe (varName x) == Just gHC_PRIM || isCompulsoryUnfolding (realIdUnfolding x)

-- | `Type` and `Constraint`. GHC makes them synonyms of `TYPE LiftedRep` and `CONSTRAINT LiftedRep`;
-- the database has it the other way round, so that the common kinds are plain constants.
isBasicKind :: TyCon -> Bool
isBasicKind tc = tc == liftedTypeKindTyCon || tc == constraintKindTyCon

-- | The arguments a user writes.
visible :: TyCon -> [Type] -> [Type]
visible tc args
  | all isVisibleTyConBinder bs, args `atMost` bs = args
  | otherwise = filterOutInvisibleTypes tc args
  where
    bs = tyConBinders tc
    atMost [] _ = True
    atMost _ [] = False
    atMost (_ : xs) (_ : ys) = atMost xs ys

-- | A type constructor's parameters in the format's order: visible ones first.
ordered :: TyCon -> [a] -> [a]
ordered tc xs = map snd vis ++ map snd inv
  where (vis, inv) = partition (isVisibleTyConBinder . fst) (zip (tyConBinders tc) xs)
