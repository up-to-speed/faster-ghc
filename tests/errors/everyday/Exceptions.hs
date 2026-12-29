module Exceptions where

import Control.Exception
import System.IO

safeRead :: FilePath -> IO String
safeRead p = readFile p `catch` \e -> return ("failed " ++ show e)

attempt :: IO ()
attempt = do
  r <- try (readFile "x")
  case r of
    Left e -> print e
    Right s -> putStr s

stop :: IO a
stop = throwIO "stopped"

data Failure = Failure String deriving Show

fail1 :: IO a
fail1 = throwIO (Failure "x")

handled :: IO Int
handled = handle (\(SomeException e) -> putStrLn (displayException e)) (return 3)

closing :: IO String
closing = bracket (openFile "x" ReadMode) hGetContents hClose

evaluated :: Int -> IO Int
evaluated n = evaluate (n `div` 0) `catch` (\DivideByZero -> 0)
