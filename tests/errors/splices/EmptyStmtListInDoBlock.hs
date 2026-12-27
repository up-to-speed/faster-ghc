{-# LANGUAGE TemplateHaskell #-}

module EmptyStmtListInDoBlock where

import Language.Haskell.TH

f = $(doE [])
