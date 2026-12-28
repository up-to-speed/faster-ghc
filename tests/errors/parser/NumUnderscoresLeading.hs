{-# LANGUAGE Haskell2010 #-}
-- `_5` and `_1e5` are names, `_1.5` is a number for the lexer.
module NumUnderscoresLeading where

a, _5, _1e5 :: Double
_5 = 5
_1e5 = 100000
a = _5 + _1e5 + _1.5
