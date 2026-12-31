-- | An instance whose method ignores its arguments: nobody looks at their types, not even to find out how large the method is.
module Deaf (Stone (..)) where

import Talking

data Stone = Stone

instance Talker Stone where
  answer _ _ _ = return (Right ["nothing", "nothing at all"])
  silence _ n = map (\x -> x * n + 1) [n, n + 1]
