{-# LANGUAGE TemplateHaskell, DuplicateRecordFields #-}
-- | An ambiguous name is an error, but the splice goes on with one of its meanings. What `recover` drops isn't told.
module SpliceAmbiguous where

import Language.Haskell.TH

data One = One { same :: Int }
data Two = Two { same :: Bool }

kept, told, later :: String
kept = $(recover [| "recovered" |] (lookupValueName "same" >>= stringE . show))
told = $(do
    first <- lookupValueName "same"
    reportError ("then " ++ show first)
    _ <- reify (mkName "same")
    stringE (show first))
later = $(lookupValueName "same" >>= stringE . show)
