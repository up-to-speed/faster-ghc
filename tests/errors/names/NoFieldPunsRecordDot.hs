{-# LANGUAGE Haskell2010, OverloadedRecordDot, OverloadedRecordUpdate, RebindableSyntax #-}

module NoFieldPunsRecordDot where

import Prelude

getField, setField :: Int
getField = 1
setField = 2

data P = P { pos :: Q }
data Q = Q { x :: Int }

f p x = p { pos.x }
