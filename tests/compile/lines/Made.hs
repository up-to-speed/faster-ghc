{-# LINE 1 "Made.hsc" #-}
-- | As hsc2hs leaves it: the interface has the hash of each file that a pragma names, if the file is there.
module Made (size, other) where
{-# LINE 3 "Made.hsc" #-}

size :: Int
size = 8
{-# LINE 5 "Nowhere.hsc" #-}

other :: Int
other = size + 1
