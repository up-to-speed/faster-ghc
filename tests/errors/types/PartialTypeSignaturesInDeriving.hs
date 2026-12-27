{-# LANGUAGE StandaloneDeriving #-}

module PartialTypeSignaturesInDeriving where

data Option a = None | Some a

deriving instance _ => Show (Option a)
