{-# LANGUAGE Haskell2010 #-}
-- | An operator's section whose argument has a type signature. GHC checks the head of the argument twice, and nobody looks at what the first check made.
module Section where

same :: [a] -> [a]
same = (`asTypeOf` (undefined :: [n]))

after :: Eq a => [a] -> a -> [Bool]
after xs y = map (== y) (same xs)
