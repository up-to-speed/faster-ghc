module Main (main) where

import qualified Pattern.Counted
import qualified Pattern.String
import Plain.Counted (Str (..))

main :: IO ()
main = print (Pattern.String.matches "a*c" "abc", Pattern.Counted.matches "xx*x" (Str 2 'x'))
