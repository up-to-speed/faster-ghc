module SectionWithoutParentheses where

data Day = Mon | Tue | Sun
  deriving Enum

week :: [Day]
week = [Mon..Sun]
