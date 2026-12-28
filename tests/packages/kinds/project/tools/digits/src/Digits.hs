module Digits (digits) where

digits :: Char -> String -> String
digits d = map (\c -> if c == '@' then d else c)
