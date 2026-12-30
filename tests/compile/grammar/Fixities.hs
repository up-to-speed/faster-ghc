{-# LANGUAGE BinaryLiterals, NumericUnderscores #-}
-- | Fixities and phases as GHC's lexer reads numbers.
module Fixities where

(%%), (%-), (%+), (%.) :: Int -> Int -> Int
a %% b = a * b
a %- b = a - b
a %+ b = a + b
a %. b = a
infixl 0x07 %%
infixr 0b110 %-
infix 0o4 %+
infixl 0_1 %.

{-# INLINE [0x1] twice #-}
twice :: Int -> Int
twice x = x %+ x

{-# NOINLINE [~0b10] thrice #-}
thrice :: Int -> Int
thrice x = x %+ x %% 3 %- 1 %- 2
