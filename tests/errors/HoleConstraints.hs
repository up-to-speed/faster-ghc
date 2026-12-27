module HoleConstraints where

class Monad m => Store m where
  fetch :: Int -> m String

copy :: (Store m, Show a) => a -> m String
copy x = do
  s <- fetch 1
  let t = s ++ show x
  _done t
