{-# LANGUAGE Haskell2010, NoImplicitPrelude, TemplateHaskellQuotes, ExplicitNamespaces, PatternSynonyms #-}
{-# OPTIONS_GHC -Wimplicit-lift -Wno-type-equality-out-of-scope #-}
-- Uses what Exports has warnings on, and quotes.
module Imports (quoted, typed, eq) where

import Exports (thing, Kind (On), pattern Named, T)
import qualified Exports as E (T (T), Kind (..))
import Language.Haskell.TH.Syntax (Exp, Quote, Code)
import Data.Kind
import Prelude (Int, (+))

quoted :: Quote m => Int -> m Exp
quoted x = [| x + thing |]

typed :: Quote m => Int -> Code m Int
typed y = [|| let f z = z in f y ||]

eq :: (a ~ Kind) => a -> a
eq On = Named
eq x = x
