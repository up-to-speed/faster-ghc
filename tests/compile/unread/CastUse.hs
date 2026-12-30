{-# LANGUAGE MagicHash #-}
-- To know what `Opened Int` is, the type checker reads all equations of the family. One has a cast around the synonym `Unpacked`. Nothing looks at that type, so GHC
-- never reads what `Unpacked` means.
module CastUse where

import CastRep
import GHC.Exts (Int#)

opened :: Int -> Holder Int#
opened n = start n

both :: Int -> String -> Int
both n s = size (opened n) + length (show s)
