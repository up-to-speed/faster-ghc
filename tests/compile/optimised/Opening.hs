{-# OPTIONS_GHC -O #-}
-- | When GHC makes the wrapper of the constructor `Stores`, it reads a field's synonym before the field's variable takes a number.
module Opening (run, runAll) where

import Control.Monad.IO.Class (MonadIO)
import Stores (Env (..), withStores)

run :: MonadIO m => Int -> m Int
run n = withStores "one" (\env -> pure (length (name env) + n))

runAll :: MonadIO m => [Int] -> m [Int]
runAll ns = mapM (\n -> withStores (show n) (\env -> pure (length (name env) + n + length ns))) ns
