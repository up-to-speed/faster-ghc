{-# LANGUAGE TypeData, DatatypeContexts #-}

module TypeDataForbidsContext where

type data Eq a => T a = MkT a
