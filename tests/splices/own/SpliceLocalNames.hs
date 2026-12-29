{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -Wall #-}
-- | Splices that look a variable up and give it back (`neat-interpolation` does this for each name in a quote). GHC knows that one binding of a `let` needs another
-- one because of that, in whichever order they stand, and that `used` is used.
module SpliceLocalNames (later, earlier, around) where

import Language.Haskell.TH

later :: String -> String
later x = let { b = $(lookupValueName "a" >>= maybe (fail "no a") varE); a = x ++ "!" } in b

earlier :: String -> String
earlier x = b where
  a = x ++ "!"
  b = $(lookupValueName "a" >>= maybe (fail "no a") varE)
  c = a

around :: String -> String -> String
around used unused = $(lookupValueName "used" >>= maybe (fail "no variable") varE)
