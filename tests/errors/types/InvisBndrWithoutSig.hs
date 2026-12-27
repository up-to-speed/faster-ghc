{-# LANGUAGE TypeAbstractions #-}

module InvisBndrWithoutSig where

data T @k (a :: k) = MkT
