{-# LANGUAGE TemplateHaskell #-}
-- | What a function inside of the code mentions comes after what the code around it does.
module Functions where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(redOf (greenBy (\e -> blueOf e black)) white)
