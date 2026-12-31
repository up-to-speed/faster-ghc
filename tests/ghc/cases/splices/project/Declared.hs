{-# LANGUAGE QuasiQuotes #-}
-- | It takes only declarations from the quoter, and something else that it names itself.
module Declared where

import Tools

[names|seven eleven|]

sum' :: Int
sum' = seven + eleven

[names|three|]
