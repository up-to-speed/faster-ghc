{-# LANGUAGE MagicHash, TemplateHaskell, UnboxedTuples #-}
module Green where

import Language.Haskell.TH

data Green = Green | Greens (Q Exp) (Q Exp) | DarkGreen !(Q Exp)
data GreenKind = LightGreen | PureGreen

green :: Q Exp
green = [| () |]

greenOf :: Q Exp -> Q Exp -> Q Exp
greenOf _ e = e

greenBy :: (Q Exp -> Q Exp) -> Q Exp
greenBy f = f green

greenIn :: Green -> Q Exp
greenIn _ = green

greenKind :: GreenKind -> Q Exp
greenKind _ = green

twoGreens :: Q Exp -> (# Q Exp, Q Exp #)
twoGreens e = (# e, e #)
