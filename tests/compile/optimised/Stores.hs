{-# OPTIONS_GHC -O #-}
-- | Strict fields that are unpacked through a newtype. Their types are synonyms of synonyms, which nothing in "Opening" reads.
module Stores (Stores (..), newStores, Env (..), withStores) where

import Cells
import Control.Monad.IO.Class (MonadIO (..))
import Data.Char (GeneralCategory)
import Data.Ratio (Ratio)
import Data.Version (Version)

type Versions = CellOf Version (Maybe Int)
type Ratios = CellOf (Ratio Int) [Bool]
type Categories = CellOf GeneralCategory Char

data Stores = Stores { versions :: !Versions, ratios :: !Ratios, categories :: !Categories }

data Env = Env { name :: !String, stores :: !Stores }

newStores :: MonadIO m => m Stores
newStores = liftIO (Stores <$> newCell <*> newCell <*> newCell)

withStores :: MonadIO m => String -> (Env -> m a) -> m a
withStores n action = do
    t <- newStores
    action Env { name = n, stores = t }
{-# INLINE withStores #-}
