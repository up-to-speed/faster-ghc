{-# LANGUAGE DataKinds, TemplateHaskell, UndecidableInstances #-}
{-# OPTIONS_GHC -ddump-splices #-}
-- Type-level strings and labels that only splices bring. GHC makes their texts when it prints them, and its maps of types stand in the order in which it made the texts.
module SpliceTypeTexts where

import Data.Proxy
import GHC.TypeLits
import GHC.OverloadedLabels
import GHC.Records
import Language.Haskell.TH

both :: (String, String)
both = (symbolVal (Proxy :: Proxy $(litT (strTyLit "zwei"))), symbolVal (Proxy :: Proxy $(litT (strTyLit "eins"))))

newtype Label = Label String
instance KnownSymbol s => IsLabel s Label where fromLabel = Label (symbolVal (Proxy :: Proxy s))

labels :: [Label]
labels = [$(labelE "gamma"), $(labelE "beta"), $(labelE "alpha"), $(labelE "beta")]

$(concat <$> mapM (\n -> [d| instance HasField $(litT (strTyLit n)) Label String where getField (Label l) = l ++ n |]) ["third", "second", "first"])

fields :: Label -> [String]
fields l = [ $(appE (appTypeE [| getField |] (litT (strTyLit "first"))) [| l |]), $(appE (appTypeE [| getField |] (litT (strTyLit "third"))) [| l |]), $(appE (appTypeE [| getField |] (litT (strTyLit "second"))) [| l |]) ]

