{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
-- | Several @COMPLETE@ pragmas. The interface has them in this order.
module Ropes.Pattern (pattern Coiled, pattern Straight, pattern Any) where

pattern Coiled :: Int
pattern Coiled <- ((> 9) -> True)
{-# COMPLETE Coiled #-}

pattern Straight :: Int
pattern Straight <- ((<= 9) -> True)
{-# COMPLETE Straight #-}
{-# COMPLETE Coiled, Straight #-}

pattern Any :: a
pattern Any <- _
{-# COMPLETE Any #-}
