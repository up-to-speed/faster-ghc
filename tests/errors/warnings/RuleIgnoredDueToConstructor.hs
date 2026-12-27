module RuleIgnoredDueToConstructor where

{-# RULES "just" forall x. Just x = Nothing #-}
