{-# LANGUAGE MagicHash, TemplateHaskell, UnboxedTuples #-}
module White where

import Language.Haskell.TH

data White = White | Whites (Q Exp) (Q Exp) | DarkWhite !(Q Exp)
data WhiteKind = LightWhite | PureWhite

white :: Q Exp
white = [| () |]

whiteOf :: Q Exp -> Q Exp -> Q Exp
whiteOf _ e = e

whiteBy :: (Q Exp -> Q Exp) -> Q Exp
whiteBy f = f white

whiteIn :: White -> Q Exp
whiteIn _ = white

whiteKind :: WhiteKind -> Q Exp
whiteKind _ = white

twoWhites :: Q Exp -> (# Q Exp, Q Exp #)
twoWhites e = (# e, e #)
