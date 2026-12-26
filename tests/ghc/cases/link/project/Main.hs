module Main where
import qualified Data.Map as M
main :: IO ()
main = do
  interact (unlines . map reverse . lines)
  print (M.toList (M.fromListWith (+) [(length w, 1 :: Int) | w <- words "one three five seven nine"]))
