-- Annotations that are strings: what the interface file has for them is known without running anything.
module Notes (shown, Box (..)) where

{-# ANN module "HLint: ignore Use camelCase" #-}
{-# ANN module ("quotes \" and ', slashes \\, lines \n\r\t, \DEL, \SO\&H, \200\&0, \1234 and \x1F600" :: String) #-}

{-# ANN shown "a function" #-}
{-# ANN shown "" #-}
shown :: Box -> String
shown (Box n) = show (hidden n)

{-# ANN hidden "a function that isn't exported: whoever reads the interface file meets its name nevertheless" #-}
hidden :: Int -> Int
hidden = (+ 1)

{-# ANN type Box "a type" #-}
{-# ANN Box "a constructor" #-}
data Box = Box Int
