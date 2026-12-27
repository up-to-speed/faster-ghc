{-# LANGUAGE OverloadedRecordDot, OverloadedRecordUpdate #-}

module NoRebindableSyntaxRecordDot where

data P = P { pos :: Q }
data Q = Q { x :: Int }

f :: P -> P
f p = p { pos.x = 2 }
