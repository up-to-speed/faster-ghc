{-# LANGUAGE CPP #-}
-- To C, a word R in front of a quotation mark begins a text without escapes that ends at a parenthesis. For Haskell nothing changes here.
module Raws (raws) where

data R = R String

raws :: [String]
raws = [ s | R s <- [R"(one)", R"-(two \" /* three)-", R "four"] ]
