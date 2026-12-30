{-# LANGUAGE MultiWayIf #-}
module ParseBarLeftOfBlock where

report :: Int -> IO ()
report x = do
    putStrLn "a number:"
    if
  |   -- the smaller ones
      x < 10 -> print x
  | otherwise -> putStrLn "many"
