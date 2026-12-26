{-# LANGUAGE GADTs, TemplateHaskell #-}
-- | What only runs while the module is compiled: splices and annotations.
module Ropes.Spliced (squares, six, one, two, four) where

import Control.Monad (replicateM)
import Data.List (nub)
import Foreign.C.Error (Errno, eOK)
import Language.Haskell.TH (Code, Con (..), Dec (..), Exp, Info (..), Q, Type (..), Specificity (..), TyVarBndr (..), mkName, reify)
import qualified Language.Haskell.TH as TH
import Text.ParserCombinators.ReadP (ReadP, eof)

import Ropes.Table (table)

{-# ANN module "runs code" #-}
{-# ANN squares (Just (3 :: Int)) #-}
squares :: [Int]
squares = $(table 3)

six :: Int
six = $$(let twos :: Int -> Code Q Int
             twos 0 = [|| 0 ||]
             twos n = [|| 2 + $$(twos (n - 1)) ||]
         in twos 3)

-- The code generator is the first to look into the two newtypes, one in each splice.
one, two :: Int
one = $(let without :: ReadP () -> Q Exp
            without _ = [| 1 |]
            {-# NOINLINE without #-}
        in without eof)
two = $(let without :: Errno -> Q Exp
            without _ = [| 2 |]
            {-# NOINLINE without #-}
        in without eOK)

data Loop a b where
    Loop :: a -> Loop a Int

-- Asks the same four times. GHC makes new type variables for each answer, but uses them only for some constructors, so `four` has from one to four.
$(do
    let variable (ForallC _ _ c) = variable c
        variable (GadtC _ ((_, VarT a) : _) _) = a
        variable _ = error "another constructor"
    as <- replicateM 4 $ do
        i <- reify ''Loop
        case i of
            TyConI (DataD _ _ _ _ [c] _) -> pure (variable c)
            _ -> fail "another declaration"
    let four' = mkName "four"
    pure
        [ SigD four' (ForallT [PlainTV a SpecifiedSpec | a <- nub as] [] (foldr (\a t -> ArrowT `AppT` VarT a `AppT` t) (TupleT 0) as))
        , FunD four' [TH.Clause [TH.WildP | _ <- as] (TH.NormalB (TH.TupE [])) []]
        ])
