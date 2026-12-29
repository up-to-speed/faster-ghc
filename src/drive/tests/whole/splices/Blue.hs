{-# LANGUAGE MagicHash, TemplateHaskell, UnboxedTuples #-}
module Blue where

import Language.Haskell.TH

data Blue = Blue | Blues (Q Exp) (Q Exp) | DarkBlue !(Q Exp)
data BlueKind = LightBlue | PureBlue

blue :: Q Exp
blue = [| () |]

blueOf :: Q Exp -> Q Exp -> Q Exp
blueOf _ e = e

blueBy :: (Q Exp -> Q Exp) -> Q Exp
blueBy f = f blue

blueIn :: Blue -> Q Exp
blueIn _ = blue

blueKind :: BlueKind -> Q Exp
blueKind _ = blue

twoBlues :: Q Exp -> (# Q Exp, Q Exp #)
twoBlues e = (# e, e #)
