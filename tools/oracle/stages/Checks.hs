{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | What GHC's functions on types and coercions return for the types and coercions of a program. The ported functions
-- in `src/exact/core` must return the same; `out/core` compares them.
--
-- An answer is a line: the function's name, its arguments and its results, both as lists of numbers. Which
-- numbers stand for types, coercions, variables or plain numbers is known to the program that reads them.
module Checks (writeChecks, writeAnswers, Ask, Arg (..), parts, spread) where

import Control.Exception (SomeException, evaluate, try)
import Control.Monad
import qualified Data.ByteString.Builder as BB
import Data.IORef
import System.Mem.StableName

import GHC.Core hiding (Arg)
import GHC.Core.Coercion
import GHC.Core.DataCon
import GHC.Core.TyCo.Compare (eqType, nonDetCmpType, pickyEqType, tcEqType, tcEqTypeVis)
import GHC.Core.TyCo.FVs
import GHC.Core.TyCo.Rep
import GHC.Core.TyCo.Tidy
import GHC.Core.TyCon (PrimElemRep (..), PrimRep (..), tyConDataCons)
import GHC.Core.Type
import GHC.Data.Pair (Pair (..))
import GHC.Types.Basic (Levity (..))
import GHC.Types.RepType
import GHC.Types.Unique (Uniquable, getKey, getUnique)
import GHC.Types.Unique.DSet (mkUniqDSet, uniqDSetToList)
import GHC.Types.Unique.Set (nonDetEltsUniqSet)
import GHC.Types.Var
import GHC.Types.Var.Env (emptyTidyEnv)
import GHC.Unit.Module.ModGuts

import qualified Data.IntMap.Strict as IM
import Data.List (elemIndex, sort)
import Data.Maybe (mapMaybe)

import Core
import Out

-- | At most this many types and coercions of a module are asked about, spread evenly over it.
limit :: Int
limit = 1500

data Arg = T Type | C Coercion | V Var | N Int

writeChecks :: FilePath -> ModGuts -> IO ()
writeChecks path g = do
  (allTypes, allCos) <- parts (mg_binds g)
  let types = spread allTypes
      cos_ = spread allCos
  writeAnswers path "checks" id $ \ask -> do
    mapM_ (typeChecks ask) (zip types (drop 1 types ++ take 1 types))
    mapM_ (coChecks ask) cos_
    mapM_ (conChecks ask) (concatMap tyConDataCons (uniqDSetToList (mkUniqDSet (mapMaybe tyConAppTyCon_maybe types))))

-- | Writes a file of `stage` with everything that a program asks.
writeAnswers :: FilePath -> String -> (Env -> Env) -> (Ask -> IO ()) -> IO ()
writeAnswers path stage change questions = do
  o <- newOut
  e <- change <$> newEnv o
  count <- newIORef (0 :: Int)
  answers <- capture o $ \o' -> do
    let e' = e { out = o' }
        ask title args results = try (evaluate (length [() | x <- results, forced x])) >>= \case
          Left x -> let _ = x :: SomeException in return ()   -- GHC panics on this one
          Right _ -> do
            modifyIORef' count (+ 1)
            w e' ("\n" <> title) >> each e' (arg e') args >> each e' (arg e') results
        arg q = \case
          T t -> ty q t
          C c -> co q c
          V v -> var q v
          N n -> n_ q n
    questions ask
  n <- readIORef count
  w e "checks" >> n_ e n >> put o answers
  wiredIn e
  fronts e >>= finish o path stage

forced :: Arg -> Bool
forced = \case
  T t -> seqType t `seq` True
  C c -> seqCo c `seq` True
  V v -> v `seq` True
  N n -> n `seq` True

type Ask = BB.Builder -> [Arg] -> [Arg] -> IO ()

typeChecks :: Ask -> (Type, Type) -> IO ()
typeChecks ask (t, u) = do
  let one title r = ask title [T t] r
      flag_ title p = ask title [T t] [N (fromEnum (p t))]
      two title p = do
        ask title [T t, T u] [N (fromEnum (p t u))]
        ask title [T t, T (tidyTopType t)] [N (fromEnum (p t (tidyTopType t)))]
  one "typeKind" [T (typeKind t)]
  one "coreView" (maybe [] (\x -> [T x]) (coreView t))
  one "coreFullView" [T (coreFullView t)]
  one "expandTypeSynonyms" [T (expandTypeSynonyms t)]
  one "tyCoVarsOfTypeList" (map V (tyCoVarsOfTypeList t))
  one "tyCoVarsOfType" (map N (sort (map key (nonDetEltsUniqSet (tyCoVarsOfType t)))))
  one "tyCoVarsOfTypeWellScoped" (map V (tyCoVarsOfTypeWellScoped t))
  one "closeOverKindsList" (map V (closeOverKindsList (tyCoVarsOfTypeList t)))
  let (vs, body) = splitForAllTyCoVars t
  one "splitForAllTyCoVars" (T body : map V vs)
  let (args, res) = splitFunTys t
  one "splitFunTys" (T res : concat [[T m, T a] | Scaled m a <- args])
  let (hd, as) = splitAppTys t
  one "splitAppTys" (T hd : map T as)
  let (bs, r) = splitInvisPiTys t
  one "splitInvisPiTys" (T r : map binder bs)
  one "tidyTopType" [T (tidyTopType t)]
  one "tidyOpenType" [T (snd (tidyOpenType emptyTidyEnv t))]
  one "typeLevity_maybe" [N (case typeLevity_maybe t of Nothing -> 0; Just Lifted -> 1; Just Unlifted -> 2)]
  one "sortKindRep" (maybe [] (\x -> [T x]) (fst <$> (sORTKind_maybe (typeKind t) >>= \(_, x) -> Just (x, ()))))
  one "topNormaliseNewType_maybe" (maybe [] (\(c, x) -> [C c, T x]) (topNormaliseNewType_maybe t))
  flag_ "isPredTy" isPredTy
  flag_ "isFamFreeTy" isFamFreeTy
  flag_ "isTauTy" isTauTy
  flag_ "typeHasFixedRuntimeRep" typeHasFixedRuntimeRep
  flag_ "isValidJoinPointType1" (isValidJoinPointType 1)
  one "typePrimRep" (map (N . repCode) (typePrimRep t))
  one "unwrapType" [T (unwrapType t)]
  flag_ "mightBeFunTy" mightBeFunTy
  let parameters = arrows (20 :: Int) t
  ask "countFunRepArgs" [T t, N parameters] [N (countFunRepArgs parameters t)]
  ask "tyConsOfType" [T t] (map N (sort (map key (nonDetEltsUniqSet (tyConsOfType t)))))
  ask "nonDetCmpType" [T t, T u] [N (fromEnum (nonDetCmpType t u))]
  two "eqType" eqType
  two "tcEqType" tcEqType
  two "pickyEqType" pickyEqType
  two "tcEqTypeVis" tcEqTypeVis
  unless (null vs || any isCoVar vs) $ do
    -- Substitute types that share variables with this one, so that binders must be renamed.
    let others = [if i == (0 :: Int) then u else mkTyVarTy v | (i, v) <- zip [0 ..] vs]
    ask "substTyWith" (T body : T u : map V vs) [T (substTyWith vs others body)]
    ask "piResultTys" [T t, T u] [T (piResultTys t [u])]
    -- `u` as a proof that it is equal to itself, hidden so that nothing sees that it is reflexive.
    let proof = mkSymCo (mkUnivCo' u)
    ask "liftCoSubstWith" [T body, T u, V (head vs)] [C (liftCoSubstWith Representational [head vs] [proof] body)]
  where
    binder = \case
      Named (Bndr v _) -> V v
      Anon (Scaled _ x) _ -> T x
    mkUnivCo' x = UnivCo (CorePrepProv True) Nominal x x
    -- How many arguments a function of this type takes at most, but not more than 20.
    arrows 0 _ = 0
    arrows n x = case unwrapType x of FunTy _ _ _ r -> 1 + arrows (n - 1) r; _ -> 0

-- | The place of a `PrimRep` in `fhc.exact.stg.Rep`; a vector is 100 and more.
repCode :: PrimRep -> Int
repCode = \case
  VoidRep -> 0
  BoxedRep Nothing -> 1
  BoxedRep (Just Lifted) -> 2
  BoxedRep (Just Unlifted) -> 3
  VecRep n e -> 100 * n + maybe 0 id (elemIndex e
    [Int8ElemRep, Int16ElemRep, Int32ElemRep, Int64ElemRep, Word8ElemRep, Word16ElemRep, Word32ElemRep, Word64ElemRep, FloatElemRep, DoubleElemRep])
  r -> maybe 99 (4 +) (elemIndex r
    [Int8Rep, Int16Rep, Int32Rep, Int64Rep, IntRep, Word8Rep, Word16Rep, Word32Rep, Word64Rep, WordRep, AddrRep, FloatRep, DoubleRep])

conChecks :: Ask -> DataCon -> IO ()
conChecks ask c = do
  let one title = ask title [V (dataConWorkId c)]
  one "dataConRepArgTys" (map (T . irrelevantMult) (dataConRepArgTys c))
  one "countConRepArgs" [N (countConRepArgs c)]
  one "dataConRuntimeRepStrictness" (map (N . fromEnum . isMarkedStrict) (dataConRuntimeRepStrictness c))

-- | A unique as a plain number.
key :: Uniquable a => a -> Int
key = fromIntegral . getKey . getUnique

coChecks :: Ask -> Coercion -> IO ()
coChecks ask c = do
  let one title r_ = ask title [C c] r_
      r = coercionRole c
  one "coercionLKind" [T (coercionLKind c)]
  one "coercionRKind" [T (coercionRKind c)]
  one "coercionRole" [N (fromEnum' r)]
  one "coercionType" [T (coercionType c)]
  one "tyCoVarsOfCoList" (map V (tyCoVarsOfCoList c))
  one "mkSymCo" [C (mkSymCo c)]
  one "mkTransCo" [C (mkTransCo c (mkSymCo c))]
  one "mkKindCo" [C (mkKindCo c)]
  one "promoteCoercion" [C (promoteCoercion c)]
  one "setNominalRole_maybe" (maybe [] (\x -> [C x]) (setNominalRole_maybe r c))
  one "tidyCo" [C (tidyCo emptyTidyEnv c)]
  one "isReflexiveCo" [N (fromEnum (isReflexiveCo c))]
  one "downgradeRole" [C (downgradeRole Phantom r c)]
  when (r == Nominal) $ one "mkSubCo" [C (mkSubCo c)]
  one "decomposePiCos" (let (cs, d) = decomposePiCos c (Pair (coercionLKind c) (coercionRKind c)) [coercionLKind c] in C d : map C cs)
  where
    fromEnum' = \case Nominal -> 0; Representational -> 1; Phantom -> 2

-- | Every type and coercion that a program mentions, each heap object once.
parts :: CoreProgram -> IO ([Type], [Coercion])
parts binds = do
  seen <- newIORef IM.empty
  ts <- newIORef []
  cs <- newIORef []
  let once :: a -> IO () -> IO ()
      once x act = do
        n <- hashStableName <$> (makeStableName $! x)
        old <- readIORef seen
        unless (IM.member n old) $ writeIORef seen (IM.insert n () old) >> act
      goT t = once t $ do
        modifyIORef' ts (t :)
        case t of
          TyVarTy _ -> return ()
          AppTy a b -> goT a >> goT b
          TyConApp _ as -> mapM_ goT as
          ForAllTy (Bndr v _) b -> goT (varType v) >> goT b
          FunTy _ _ a b -> goT a >> goT b
          LitTy _ -> return ()
          CastTy a c -> goT a >> goC c
          CoercionTy c -> goC c
      goC c = once c $ do
        modifyIORef' cs (c :)
        case c of
          Refl t -> goT t
          GRefl _ t m -> goT t >> (case m of MRefl -> return (); MCo k -> goC k)
          TyConAppCo _ _ as -> mapM_ goC as
          AppCo a b -> goC a >> goC b
          ForAllCo v k b -> goT (varType v) >> goC k >> goC b
          FunCo _ _ _ m a b -> goC m >> goC a >> goC b
          AxiomInstCo _ _ as -> mapM_ goC as
          AxiomRuleCo _ as -> mapM_ goC as
          UnivCo _ _ a b -> goT a >> goT b
          SymCo a -> goC a
          TransCo a b -> goC a >> goC b
          SelCo _ a -> goC a
          LRCo _ a -> goC a
          InstCo a b -> goC a >> goC b
          KindCo a -> goC a
          SubCo a -> goC a
          CoVarCo _ -> return ()
          HoleCo _ -> return ()
      goV v = goT (varType v)
      goB = \case
        NonRec v e -> goV v >> goE e
        Rec ps -> forM_ ps $ \(v, e) -> goV v >> goE e
      goE = \case
        Var _ -> return ()
        Lit _ -> return ()
        App f a -> goE f >> goE a
        Lam v b -> goV v >> goE b
        Let b e -> goB b >> goE e
        Case e v t as -> goE e >> goV v >> goT t >> forM_ as (\(Alt _ vs r) -> mapM_ goV vs >> goE r)
        Cast e c -> goE e >> goC c
        Tick _ e -> goE e
        Type t -> goT t
        Coercion c -> goC c
  mapM_ goB binds
  (,) <$> (reverse <$> readIORef ts) <*> (reverse <$> readIORef cs)

spread :: [a] -> [a]
spread xs
  | n <= limit = xs
  | otherwise = go (0 :: Int) xs
  where
    n = length xs
    step = (n + limit - 1) `div` limit
    go i = \case
      [] -> []
      y : ys -> [y | i `mod` step == 0] ++ go (i + 1) ys
