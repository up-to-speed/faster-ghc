module SeveralUnsolved where

f :: a -> a -> String
f x y = show x ++ show (x < y) ++ show (x == y)

g x = f' (x + 1) (x ++ "")
  where
    f' :: (Num a, Ord a, Show b) => a -> b -> String
    f' _ _ = ""

h :: Eq a => a -> String
h x = show (x, x < x)
