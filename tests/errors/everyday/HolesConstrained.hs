module HolesConstrained where

import qualified Data.Map as Map

total :: (Ord k, Num v) => [(k, v)] -> Map.Map k v
total = foldr (\(k, v) m -> _ k v m) Map.empty

sizes :: Foldable t => t [a] -> Int
sizes xs = foldr (\x n -> _f x + n) 0 xs

class Monad m => Logger m where
  write :: String -> m ()

logged :: Logger m => Int -> m Int
logged n = do
  _ ("got " ++ show n)
  pure _
