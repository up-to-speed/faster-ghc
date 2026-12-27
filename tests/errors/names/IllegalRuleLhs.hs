module IllegalRuleLhs where

{-# RULES "id" forall x. (\y -> y) x = x #-}
