{-# LANGUAGE TemplateHaskell #-}
-- | What only runs while the module is compiled: splices and annotations.
module Ropes.Spliced (squares, six, one, two) where

import Foreign.C.Error (Errno, eOK)
import Language.Haskell.TH (Code, Exp, Q)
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
