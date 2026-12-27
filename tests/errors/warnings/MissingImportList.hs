-- flags: -Wmissing-import-lists
module MissingImportList where

import Data.Maybe (Maybe (..))

x :: Maybe Int
x = Nothing
