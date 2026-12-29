{-# LANGUAGE TemplateHaskell #-}
-- | Of two pieces of code, the one that mentions more comes first.
module More where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(redBy (\e -> greenOf (blueOf (whiteOf e black) e) (blackOf green e)))
