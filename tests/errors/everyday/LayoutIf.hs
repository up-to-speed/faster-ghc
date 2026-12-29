module LayoutIf where

main :: IO ()
main = do
  x <- getLine
  if x == "a"
    then putStrLn "a"
  putStrLn "b"
