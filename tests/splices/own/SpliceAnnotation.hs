{-# LANGUAGE TemplateHaskell #-}
module SpliceAnnotation where

{-# ANN answer (error "no annotation" :: String) #-}
answer :: Int
answer = 1
