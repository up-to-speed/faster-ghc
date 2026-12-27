{-# LANGUAGE DataKinds, KindSignatures #-}
module RecursivePromotion where

data T = A | B (P 'A)

data P (t :: T) = P

data U (u :: 'A) = U
