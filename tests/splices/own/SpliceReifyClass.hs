{-# LANGUAGE TemplateHaskell #-}
-- | GHC reads what it tells about a class in another order than it tells it. It also reads the instances of the class's type families, and then leaves them out.
module SpliceReifyClass where

import GHC.Exts (IsList)
import GHC.Generics (Generic)
import Language.Haskell.TH

counts :: [(String, Int, Int)]
counts =
  $(listE
      [ do ClassI (ClassD _ name _ _ parts) instances <- reify c
           [| ($(stringE (nameBase name)), $(litE (integerL (toInteger (length parts)))), $(litE (integerL (toInteger (length instances))))) |]
      | c <- [''IsList, ''Generic] ])

described :: Int -> String
described n = concat [name ++ " " ++ show (parts + n) | (name, parts, _) <- counts]
