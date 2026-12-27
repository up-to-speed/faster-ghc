{-# LANGUAGE OverloadedRecordDot, OverloadedRecordUpdate, RebindableSyntax #-}

module OverloadedRecordUpdateNoQualifiedFields where

import Prelude

f r = r{Data.x = 1}
