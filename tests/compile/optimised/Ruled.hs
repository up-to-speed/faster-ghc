{-# OPTIONS_GHC -O2 #-}
-- | A function with a rule whose result has a local function that is inlined late, and one that calls it only where a later pass sees that it can't.
module Ruled (stepped, unlikely) where

stepped :: Enum a => a -> [a]
stepped x = [x, succ x, x]
{-# INLINABLE [1] stepped #-}

{-# RULES "stepped/Int" [1] stepped = \x -> let { step :: Int -> Int; step y = y * 7 + length (show y); {-# INLINE [0] step #-} } in [step x, step (step x), x] #-}

unlikely :: (Enum a, Show a) => a -> [a]
unlikely x | never x = stepped (succ x) | otherwise = reverse (enumFromTo x (toEnum (length (show x))))
{-# INLINABLE unlikely #-}

never :: a -> Bool
never _ = False
{-# INLINE [2] never #-}
