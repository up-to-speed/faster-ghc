{-# LANGUAGE DataKinds, TypeFamilies, UndecidableInstances #-}
-- GHC makes the text of a type-level string when something first looks at it, and the constants for the types of `First`, `Second` and `Third` in the object file stand in that order.
-- When it checks a closed family it compares each equation with those before it, but only their left sides, and only as far as an earlier one could make the later one useless.
-- Whether two equations contradict each other it asks when one of them applies. Until then the strings in the constructors' types have been looked at.
module Equations where

import Data.Proxy
import GHC.TypeLits

newtype L (t :: Symbol) = L Int

-- It looks at the earlier equation first: `"damp"`, `"calm"`, `"breeze"`.
type family One (s :: Symbol) where
  One "damp" = L "fog"
  One "calm" = L "gale"
  One "breeze" = L "hail"

one :: One "breeze" -> One "breeze"
one x = x

data First = First (L "calm") (L "breeze") (L "damp")

-- It looks at `"kelp"` and `"moss"` only: `"kelp"` can't match the variable of the second equation, so it doesn't go on to `"mist"` and `"rain"`.
type family Two (a :: Symbol) (b :: Symbol) where
  Two "kelp" "mist" = L "kelp"
  Two a "rain" = L "loam"
  Two "moss" a = L "moss"

two :: Two "moss" "silt" -> L "moss"
two x = x

data Second = Second (L "silt") (L "rain") (L "mist") (L "moss") (L "kelp")

-- Nothing looks at the right sides before `three`.
type family Three a :: Symbol where
  Three Int = "umber"
  Three a = "teal"

three :: String
three = symbolVal (Proxy :: Proxy (Three Char))

data Third = Third (L "umber") (L "teal")
