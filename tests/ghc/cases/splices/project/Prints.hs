{-# LANGUAGE TemplateHaskell #-}
module Prints where

import Language.Haskell.TH
import System.IO

$(runIO (putStrLn "to the output" >> hPutStrLn stderr "to the errors") >> pure [])
