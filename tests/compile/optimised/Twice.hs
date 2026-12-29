{-# OPTIONS_GHC -O2 #-}
-- | `first` and `second` pass the same function, but for the name of its type variable, which stands below a cast in the function's type. GHC keeps both: to compare
-- such types it looks for the variables of both among the binders of the first one (`eqDeBruijnType` in GHC.Core.Map.Type).
module Twice (Action(..), helper, first, second) where

newtype Reader r m a = Reader { runReader :: r -> m a }
newtype Action a = Action (Reader (Int, Int) IO a)

helper :: Bool -> v -> (Action Int -> Action v -> Action v) -> Action v
helper b v f = Action (Reader (\e@(x, _) -> do
  print x
  let Action (Reader g) = f (Action (Reader (\(y, _) -> pure y))) (Action (Reader (\_ -> pure v)))
  if b then g (x + 1, x) else g e))
{-# NOINLINE helper #-}

first :: Bool -> v -> Action v
first b v = helper b v (flip const)

second :: Bool -> v -> Action v
second b v = helper (not b) v (flip const)
