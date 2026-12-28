{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -ddump-splices #-}
-- What `-ddump-splices` shows of names that aren't in scope and whose modules a package hides: with the package's id, where messages have its name and version.
module SpliceHiddenModules where

import Data.Time.Calendar (toGregorian)
import Data.Time.Clock (getCurrentTime)
import Language.Haskell.TH

-- `Data.Time.Calendar.Days` and `Data.Time.Clock.Internal.UTCTime` are hidden.
$(do VarI _ day _ <- reify 'toGregorian
     VarI _ now _ <- reify 'getCurrentTime
     pure [TySynD (mkName "OfDay") [] day, TySynD (mkName "Now") [] now])

now :: Now
now = getCurrentTime

-- A module that isn't hidden, and one of the package that every module uses
firstOf :: $(do VarI _ t _ <- reify 'toGregorian
                AppT (AppT ArrowT day) _ <- pure t
                [t| $(pure day) -> Integer |])
firstOf d = case toGregorian d of (y, _, _) -> y
