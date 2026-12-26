-- | Shows a colour.
module Main (main) where

import Paint

-- | The program.
main :: IO ()
main = print (mix black white)
