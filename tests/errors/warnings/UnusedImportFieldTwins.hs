-- needs: FieldTwinOne.hs FieldTwinTwo.hs
{-# OPTIONS_GHC -Wunused-imports #-}
-- Only the import that the update names is used: `width` alone would be ambiguous.
module UnusedImportFieldTwins where

import FieldTwinOne (One, width)
import qualified FieldTwinOne as P
import FieldTwinTwo

wider :: One -> One
wider x = x { P.width = 3 }

deep :: Two -> Int
deep = depth
