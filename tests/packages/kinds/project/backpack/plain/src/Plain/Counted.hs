module Plain.Counted where

data Str = Str Int Char

unpack :: Str -> String
unpack (Str n c) = replicate n c
