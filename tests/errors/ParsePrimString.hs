{-# LANGUAGE MagicHash #-}
module ParsePrimString where

import GHC.Exts

a, b, c :: Ptr Char
a = Ptr "caf\233 é"#
b = Ptr "\x100"#
c = Ptr "price: 5 €"#

d = \ -> 1
