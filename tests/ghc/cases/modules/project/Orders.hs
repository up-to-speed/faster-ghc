module Orders where
f :: Int -> Ordering -> Int
f x LT = x
f x _ = x + 1
