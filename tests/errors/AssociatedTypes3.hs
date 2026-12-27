{-# LANGUAGE TypeFamilies #-}
module AssociatedTypes3 where

class C a where
  type T a

class Two a b where
  type P a b
  data Q b a

instance C Int where
  type T Bool = Char

instance C [a] where
  type T [b] = b

instance Two Int Bool where
  type P Bool Int = Char
  data Q Int Bool = Q
