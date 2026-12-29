{-# LANGUAGE MagicHash, TemplateHaskell, UnboxedTuples #-}
module Red where

import Language.Haskell.TH

data Red = Red | Reds (Q Exp) (Q Exp) | DarkRed !(Q Exp)
data RedKind = LightRed | PureRed

red :: Q Exp
red = [| () |]

redOf :: Q Exp -> Q Exp -> Q Exp
redOf _ e = e

redBy :: (Q Exp -> Q Exp) -> Q Exp
redBy f = f red

redIn :: Red -> Q Exp
redIn _ = red

redKind :: RedKind -> Q Exp
redKind _ = red

twoReds :: Q Exp -> (# Q Exp, Q Exp #)
twoReds e = (# e, e #)
