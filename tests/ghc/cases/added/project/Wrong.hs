{-# LANGUAGE TemplateHaskell #-}
module Wrong where

import Language.Haskell.TH.Syntax

return [] <* addForeignSource LangC "int wrong(void) { return nothing; }\n"
