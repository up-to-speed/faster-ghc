{-# LANGUAGE Haskell2010 #-}

module NonTypeVarArgInConstraint where

f :: Eq [a] => a -> a
f x = x
