module PureBind where

import Data.IORef
import System.IO

twice :: IORef Int -> IO ()
twice r = do
  n <- readIORef r
  m <- n * 2
  writeIORef r m

lengthOf :: FilePath -> IO Int
lengthOf p = length (readFile p)

firstLine :: FilePath -> IO String
firstLine p = do
  text <- readFile p
  head (lines text)

copy :: FilePath -> FilePath -> IO ()
copy a b = writeFile b (readFile a)

ask :: String -> IO Bool
ask q = do
  putStr q
  hFlush
  a <- getLine
  a == "y"

loop :: IORef Int -> IO ()
loop r = if readIORef r > 10 then return () else modifyIORef r succ >> loop r

numbers :: IO [Int]
numbers = do
  line <- getLine
  map read (words line)

joined :: IO String
joined = getLine ++ getLine
