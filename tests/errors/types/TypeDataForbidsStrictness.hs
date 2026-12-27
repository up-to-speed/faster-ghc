{-# LANGUAGE TypeData #-}

module TypeDataForbidsStrictness where

type data T a = Cons !a
