{-# LANGUAGE DataKinds, FlexibleContexts, FlexibleInstances, ScopedTypeVariables, TypeFamilies, UndecidableInstances #-}
-- | A given `Unsatisfiable` is evidence for everything under it.
module NoInstance where

import GHC.TypeError (ErrorMessage (..), Unsatisfiable, unsatisfiable)

instance Unsatisfiable (Text "functions can't be compared") => Eq (a -> b) where
  (==) = unsatisfiable

instance Unsatisfiable (Text "functions can't be shown") => Show (a -> b)

classes :: Unsatisfiable (Text "no") => a -> Bool
classes x = x == x && show (x, 'c') == ""

nested :: forall a b. (Unsatisfiable (Text "no"), Ord b) => a -> b -> Bool
nested x y = let both z = (z, y) > (z, y) || x == x in both (Just y)

type family F a

equality :: Unsatisfiable (Text "no") => a -> F a
equality x = x
