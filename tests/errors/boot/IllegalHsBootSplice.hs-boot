{-# LANGUAGE TemplateHaskell #-}

module IllegalHsBootSplice where

f :: Int

$(return [])
