{-# OPTIONS_GHC -O #-}
-- | Two calls through the runtime system in a row. The code of a function is a chain of pieces, and GHC looks at them in another order than they stand in:
-- what the newtypes hold is read then, which gives the labels here their numbers.
module TwoUnknown where

import Known
import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: Shown -> [(Int, Int)] -> IO ()
run shown = go
  where
    go [] = return ()
    go ((a, b) : rest) = do
      slow1 shown a n1
      slow2 shown b n2
      go rest
