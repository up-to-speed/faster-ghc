{-# LANGUAGE TemplateHaskell #-}
-- | So is each function and each value of a `let` that isn't built at once.
module Loops where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(let { odds = blueOf evens (redOf green black); evens = whiteOf odds green } in greenOf odds
  (let whites = Whites red black in whiteIn whites))
