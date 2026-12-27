{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE TemplateHaskellQuotes #-}
-- | Quotations. The rule for `lift` at strings is better than the instance's method, whose code isn't read then; and `pprint` looks at what a method gives.
module Lifted (Label(..), Tagged(..), describe) where

import Language.Haskell.TH (Dec, Exp, pprint)
import Language.Haskell.TH.Syntax (Lift(..), unsafeCodeCoerce)

newtype Label = Label String
data Tagged = Tagged { tag :: Label, note :: String, weight :: Int }

instance Lift Label where
  lift (Label s) = [| Label s |]
  liftTyped = unsafeCodeCoerce . lift

instance Lift Tagged where
  lift (Tagged t s w) = [| Tagged t s w |]
  liftTyped = unsafeCodeCoerce . lift

describe :: Exp -> [Dec] -> String
describe e ds = pprint e ++ concatMap (\d -> '\n' : pprint d) ds
