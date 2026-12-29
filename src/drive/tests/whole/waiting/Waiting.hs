{-# LANGUAGE DataKinds #-}
{-# OPTIONS_GHC -fdefer-type-errors -Wno-deferred-type-errors #-}
module Waiting where

import Data.Proxy
import Entries

none :: Bool
none = entry ('a' :. End)

other :: String
other = show (below (Proxy :: Proxy "inner") entries :: Entries '[Int])

unnamed :: String
unnamed = show (below (Proxy :: Proxy "outer") entries :: Entries '[Char])

entries :: Entries '[Char, Named "inner" '[Char]]
entries = 'a' :. Named ('b' :. End) :. End

number :: String
number = 1
