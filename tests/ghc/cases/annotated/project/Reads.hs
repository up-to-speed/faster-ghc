{-# LANGUAGE TemplateHaskell #-}
module Reads (main) where

import Kinds
import Language.Haskell.TH
import Language.Haskell.TH.Syntax
import Marks

{-# ANN own (Mark 4 ["here"]) #-}
{-# ANN module "this module" #-}
{-# ANN module "and more" #-}
{-# ANN own (Mark 5 []) #-}
own :: Int
own = double 1

-- | The annotations above don't count yet.
early :: String
early = $(said (AnnLookupName 'own))

others :: [String]
others = [$(said (AnnLookupName 'double)), $(said (AnnLookupName ''Plain)), $(said (AnnLookupName 'Plain)), $(said (AnnLookupName 'Other)), $(said (AnnLookupModule (Module (PkgName "main") (ModName "Marks")))), $(said (AnnLookupModule (Module (PkgName "main") (ModName "Far"))))]

return []

late :: [String]
late = [$(said (AnnLookupName 'own)), $(thisModule >>= said . AnnLookupModule)]

main :: IO ()
main = mapM_ putStrLn (show own : early : others ++ late)
