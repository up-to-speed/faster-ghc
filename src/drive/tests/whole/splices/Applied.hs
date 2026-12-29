{-# LANGUAGE TemplateHaskell #-}
-- | An application pushes its arguments from the last to the first, then the function.
module Applied where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(redOf green (blueOf white black))
