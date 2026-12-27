{-# LANGUAGE PartialTypeSignatures #-}

module DerivWildcardYourself where

data T f = MkT (f Int)

deriving instance _ => Eq (T f)
