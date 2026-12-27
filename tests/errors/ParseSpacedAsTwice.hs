module ParseSpacedAsTwice where

firsts :: [Int] -> [Int]
firsts (xs @ (x : _)) = x : xs
firsts [] = []

pairs :: Maybe (Int, Int) -> Int
pairs m = case m of
  Just (p @ (a, _)) -> a + fst p
  q @ Nothing -> length q

lasts :: [[Int]] -> IO ()
lasts yss = do
  (ys @ (y : _)) : _ <- pure yss
  print (y : ys)

nested :: [[Int]] -> Int
nested ((xs @ (x : _)) @ ((y @ z) : _) : (a @ b)) = x + y
