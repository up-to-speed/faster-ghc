{-# LANGUAGE TypeData #-}

module TypeDataForbidsDeriving where

type data T = MkT
  deriving Show
