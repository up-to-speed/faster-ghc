{-# LANGUAGE Haskell2010, PatternSynonyms #-}
{-# OPTIONS_GHC -Wincomplete-export-warnings #-}
-- Pragmas on exports.
module Exports ( {-# DEPRECATED "Not here." #-} thing, module Exports, {-# WARNING "Careful." #-} Kind (.., Named), T (..), Kind ) where

thing :: Int
thing = 1

data Kind = On | Off

pattern Named :: Kind
pattern Named = On

data T = T
