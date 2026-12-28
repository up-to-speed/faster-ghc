-- How many instances of `Show` GHC counts depends on the interfaces that it has read until then, among others for the hole's fits.
module HoleBesideShow where

a :: IO ()
a = print _

b :: IO ()
b = print [1000000 _, _more]
