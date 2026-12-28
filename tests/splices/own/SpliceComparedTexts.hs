{-# LANGUAGE DataKinds, TemplateHaskell, TypeFamilies, UndecidableInstances #-}
-- GHC makes the text of a type-level string when something first looks at it, and the constants for the types below the splice stand in that order in the object file.
module SpliceComparedTexts where

import Data.Proxy
import GHC.TypeLits

newtype L (t :: Symbol) = L Int

-- The second equation compares a string with itself.
type family In (s :: Symbol) (ss :: [Symbol]) :: Bool where
  In s '[] = 'False
  In s (s ': ss) = 'True
  In s (t ': ss) = In s ss

one :: Proxy (In "elm" '["elm", "ash", "oak"]) -> Proxy 'True
one = id

-- The third equation applies, and then GHC compares its right side with those of the others, the nearest first.
type family Name a :: Symbol where
  Name Int = "umber"
  Name Bool = "ochre"
  Name a = "teal"

two :: String
two = symbolVal (Proxy :: Proxy (Name Char))

-- Two times the same synonym without arguments are equal, whatever it stands for.
type Fir = "fir"

three :: L Fir -> L Fir
three x = x

four :: L "yew" -> L "yew"
four x = x

$(pure [])

data First = First (L "oak") (L "elm") (L "ash")

data Second = Second (L "umber") (L "ochre") (L "teal")

data Third = Third (L "fir") (L "yew")
