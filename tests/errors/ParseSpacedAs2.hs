module ParseSpacedAs2 where

pairs xs@(_ : ys) zs @ [] = zip xs ys
