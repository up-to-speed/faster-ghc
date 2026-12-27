{-# LANGUAGE TemplateHaskell #-}

module MismatchedBrackets where

f x = $( [|| x ||] )
