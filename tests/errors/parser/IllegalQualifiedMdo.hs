{-# LANGUAGE RecursiveDo #-}

module IllegalQualifiedMdo where

import qualified Prelude as P
import Prelude

main :: IO ()
main = P.mdo
  print 1
