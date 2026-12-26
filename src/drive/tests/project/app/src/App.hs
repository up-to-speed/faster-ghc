module App (run) where

import Data.Shape
import Data.Shape.Extras

-- | C code that calls the C code of `shapes`.
foreign import ccall "app_twice" twice :: Double -> Double

run :: [String] -> IO ()
run args = do
  putStrLn versionText
  putStr (report [square 2, Circle 2])
  putStrLn ("twice " ++ show (twice 3))
  mapM_ putStrLn args
