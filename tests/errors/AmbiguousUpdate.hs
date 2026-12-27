{-# LANGUAGE DuplicateRecordFields #-}
module AmbiguousUpdate where

data Apple = Apple { x :: Int, y :: Int }
data Berry = Berry { x :: Int, y :: Int }
data Cherry = Cherry { x :: Int }

f r = r { x = 1 }

g r = r { x = 1, y = 2 }

h :: Maybe Int -> Maybe Int
h r = r { x = 1 }

i r = (r :: Maybe Int) { x = 3 }
