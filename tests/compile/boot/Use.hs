module Main where
import Node
import Deep.Walk (walk, last_)
main :: IO ()
main = do
  print (size start)
  putStrLn (walk (0 `cons` fmap depth' start) ++ known Red ++ show (last_ start, around (Green 2 False) "ab"))
  where depth' c = case c of { Green { depth = d } -> d; _ -> 7 :: Int }
