-- | Not the module of @base@.
module Data.List (longest) where

longest :: Ord b => [(a, b)] -> Maybe a
longest [] = Nothing
longest ((x, n) : rest) = Just (go x n rest)
  where
    go best _ [] = best
    go best m ((y, k) : more)
      | k > m = go y k more
      | otherwise = go best m more
