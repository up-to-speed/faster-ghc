{-# LANGUAGE Haskell2010, MagicHash #-}
module NumUnderscoresLeadingHash where

import GHC.Exts

a :: Double
a = D# _1.5e+3##
