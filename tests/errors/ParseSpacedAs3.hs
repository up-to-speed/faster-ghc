module ParseSpacedAs3 where

pairs (Just xs @ (_ : ys)) = zip xs ys
