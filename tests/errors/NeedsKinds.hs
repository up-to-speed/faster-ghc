{-# LANGUAGE Haskell2010 #-}
module NeedsKinds where

data T (f :: * -> *) = T (f Int)

data V = V !(Maybe Int) {-# UNPACK #-} !Int

data Empty

type family F (a :: *) :: *
