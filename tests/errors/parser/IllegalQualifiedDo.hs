module IllegalQualifiedDo where

import qualified Prelude as P
import Prelude

main :: IO ()
main = P.do
  print 1
