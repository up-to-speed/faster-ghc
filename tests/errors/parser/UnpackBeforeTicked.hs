{-# LANGUAGE TypeOperators #-}
module UnpackBeforeTicked where

type S = Maybe ({-# UNPACK #-} `Either` Int)
