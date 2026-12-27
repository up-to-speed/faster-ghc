module DerivingExistential where

import Data.Data
import GHC.Generics

data W a = forall b. W a b deriving (Generic, Show)

data V a = forall b. Show b => V a b deriving Data
