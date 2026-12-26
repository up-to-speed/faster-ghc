{-# LANGUAGE ForeignFunctionInterface #-}
module Foreign.One where
foreign export ccall one :: Int
one :: Int
one = 1
