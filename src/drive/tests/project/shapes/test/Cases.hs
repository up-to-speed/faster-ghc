{-# LANGUAGE OverloadedRecordDot #-}
module Cases (cases) where

import Data.Shape
import Data.Shape.Embedded (embedded, greeted)
import Data.Shape.Extras
import qualified Data.Map as Map
import System.Directory (doesFileExist)

cases :: IO [(String, Bool)]
cases = do
  found <- names
  here <- doesFileExist "shapes.cabal"
  pure
    [ ("area", area (square 3) == 9 && area (Circle 1) == 3)
    , ("data files", found == ["circle", "rectangle"])
    , ("embedded", lines embedded == found)
    , ("greeted", greeted == "hello hello")
    , ("version", versionText == "shapes 0.2.1")
    , ("limit", limit == 40)
    , ("cpp", Map.lookup "extra" extra == Just 3)
    , ("directory", here)
    , ("fields", width + (Box 1 2).height == 9)
    ]
