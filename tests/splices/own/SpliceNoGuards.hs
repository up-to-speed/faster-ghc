{-# LANGUAGE TemplateHaskell, MultiWayIf #-}
module SpliceNoGuards where

import Language.Haskell.TH

answer :: Int
answer = $(multiIfE [])
