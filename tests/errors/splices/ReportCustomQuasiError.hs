{-# LANGUAGE TemplateHaskell #-}

module ReportCustomQuasiError where

import Language.Haskell.TH

$(fail "Not written yet.")

f = $(reportWarning "Careful!" >> [| 1 |])

g = $(reportError "No!" >> [| 1 |])
