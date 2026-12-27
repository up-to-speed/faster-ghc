{-# LANGUAGE TemplateHaskell #-}
-- A quotation of declarations in the code that is shown after an exception
module SpliceQuotedCode where

import Language.Haskell.TH

$(do ds <- [d| data T = A | B; f :: Int; f = 3 |]
     none <- [d| |]
     error ("declarations: " ++ show (length (ds ++ none))))
