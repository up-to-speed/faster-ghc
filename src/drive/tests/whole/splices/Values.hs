{-# LANGUAGE TemplateHaskell #-}
-- | A piece of code has the constructors behind the variables, whichever comes first.
module Values where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(redOf (greenIn (Greens blue white)) (blackIn (DarkBlack red)))
