module Renamed (sizes, title) where

import qualified Base.Prelude as Base
import qualified Data.Map as Map
import Data.List (sort)
import High
import High.Other
import One

sizes :: Map.Map String Base.Integer
sizes = Map.insertWith (\_ old -> old) "high" 0 (Map.fromList [("high", high), ("low", low), ("other", toInteger other)])

title :: String
title = shout (sort "renamed")
