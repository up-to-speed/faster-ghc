module RuleLhsTooComplicated where

import Data.Coerce

newtype Age = Age Int

{-# RULES "age" forall x. coerce x = Age x #-}
