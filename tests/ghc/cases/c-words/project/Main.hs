{-# LANGUAGE CApiFFI #-}
module Main where
import Foreign.C
foreign import capi "old.h old_way" oldWay :: CInt -> CInt
main :: IO ()
main = print (oldWay 3)
