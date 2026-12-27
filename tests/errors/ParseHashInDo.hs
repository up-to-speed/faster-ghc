module ParseHashInDo (greet) where

greet :: IO ()
greet = do

#ifdef LOUD
  putStrLn "HELLO"
#else
  putStrLn "hello"
#endif
