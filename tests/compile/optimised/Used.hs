{-# OPTIONS_GHC -O #-}
-- | The same newtype as in `Unread`, but a clause uses its field.
module Used where

import Unopened

below :: Maybe (Reader a) -> Reader a -> Int
below (Just (Reader _)) _ = 1
below Nothing (Reader r) = case r 3 of { Shut n -> n; Open _ -> 2 }
below _ (Reader _) = 3

scaled :: Int -> Int -> [Int] -> [Int]
scaled n m = map (\x -> x * n + m)
