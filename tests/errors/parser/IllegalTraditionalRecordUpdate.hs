{-# LANGUAGE NoTraditionalRecordSyntax #-}

module IllegalTraditionalRecordUpdate where

f r = r { x = 1 }
