{-# LANGUAGE MagicHash, TemplateHaskell, UnboxedTuples #-}
module Black where

import Language.Haskell.TH

data Black = Black | Blacks (Q Exp) (Q Exp) | DarkBlack !(Q Exp)
data BlackKind = LightBlack | PureBlack

black :: Q Exp
black = [| () |]

blackOf :: Q Exp -> Q Exp -> Q Exp
blackOf _ e = e

blackBy :: (Q Exp -> Q Exp) -> Q Exp
blackBy f = f black

blackIn :: Black -> Q Exp
blackIn _ = black

blackKind :: BlackKind -> Q Exp
blackKind _ = black

twoBlacks :: Q Exp -> (# Q Exp, Q Exp #)
twoBlacks e = (# e, e #)
