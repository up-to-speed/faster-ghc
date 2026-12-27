{-# LANGUAGE CApiFFI #-}
module ForeignTypes where

import Foreign

data T = T

foreign import ccall "f1" f1 :: Int -> Maybe Int
foreign import ccall "f2" f2 :: Maybe Int -> Int
foreign import ccall "f3" f3 :: T -> IO T
foreign import ccall "f4" f4 :: a -> IO ()
foreign import ccall "&f5" f5 :: Int
foreign import ccall "dynamic" f6 :: Int -> Int
foreign import ccall "wrapper" f7 :: Int -> IO (FunPtr Int)
foreign import capi "f13" f13 :: [Int] -> IO ()

foreign export ccall g1 :: Int -> Maybe Int
foreign export ccall g2 :: Int -> Int

g1 :: Int -> Maybe Int
g1 = Just

g2 :: Int -> Bool
g2 = even
