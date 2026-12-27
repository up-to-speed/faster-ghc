{-# LANGUAGE TemplateHaskell, ParallelListComp #-}

module EmptyStmtsGroupInParallelComp where

import Language.Haskell.TH

f = $(compE [parS [[bindS wildP [| [1] |]], []], noBindS [| 1 |]])
