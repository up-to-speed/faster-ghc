{-# LANGUAGE AlternativeLayoutRule, AlternativeLayoutRuleTransitional #-}

module WarnTransitionalLayoutBar where

f :: Bool -> Bool
f x = case x of
 True -> False
 False
 | True -> True
