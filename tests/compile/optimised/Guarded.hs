{-# OPTIONS_GHC -O #-}
-- | Guards become a @case@ whose type is that of the second alternative, a synonym here. The simplifier puts variables into it and leaves it unread.
module Guarded (Bytes, encoded) where

type Bytes = String

encoded :: Char -> Bytes
encoded c
    | i >= 0 && i <= 127 = [toEnum i]
    | i >= 128 && i <= 0x7FF = [toEnum (0xC0 + i `div` 0x40), toEnum (0x80 + i `mod` 0x40)]
    | otherwise = error ("bad" ++ show i)
  where i = fromEnum c
