{-# LANGUAGE LambdaCase #-}
-- | The file ends with two blanks and no newline. GHC's lexer applies the layout rule there once more, in the column of the alternatives, and the semicolon that it
-- adds belongs to the place of the @\case@, which stands in the error at run time.
module Choice (choice) where

choice :: Maybe Int -> Int
choice = \ case
  Just 1 -> 2
  Just 3 -> 4
  