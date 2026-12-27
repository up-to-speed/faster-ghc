module ParseTypeSplice2 where

f :: $(id [t| Int |])
f = undefined
