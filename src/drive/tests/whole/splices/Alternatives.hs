{-# LANGUAGE TemplateHaskell #-}
-- | The alternatives of a `case` are code of their own, in the order of the constructors, and the default one is the last.
module Alternatives where

import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(case Greens red blue of { DarkGreen _ -> blueIn Blue; Greens e _ -> whiteOf e e; _ -> black })
