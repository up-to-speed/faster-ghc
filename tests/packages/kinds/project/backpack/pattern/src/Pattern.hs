module Pattern (matches) where

import Str (Str, unpack)

-- | Whether a text fits a pattern, in which a star stands for anything.
matches :: String -> Str -> Bool
matches p = go p . unpack
  where
    go ('*' : rest) text = any (go rest) (suffixes text)
    go (c : rest) (d : text) = c == d && go rest text
    go [] [] = True
    go _ _ = False
    suffixes text = text : case text of { [] -> []; _ : more -> suffixes more }
