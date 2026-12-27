{-# LANGUAGE TypeFamilies #-}
module ParseInferredInstance where

data family D a
data instance forall {a :: *}. D [a] = D a
