{-# OPTIONS_GHC -Wprepositive-qualified-module #-}
module ParseStarBefore where

import qualified Data.List
import qualified Data.Map as

data T (f :: * -> *) = T (f Int)
