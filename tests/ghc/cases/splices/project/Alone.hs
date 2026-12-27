{-# LANGUAGE TemplateHaskell #-}
-- | Its splices need nothing but packages.
module Alone where

import Language.Haskell.TH

place :: String
place = $(do
  l <- location
  stringE (loc_module l ++ " in " ++ loc_filename l))

both :: (Int, Int) -> Int
both = $(do
  names <- mapM (\n -> newName ("x" ++ show n)) [1 .. 2 :: Int]
  lamE [tupP (map varP names)] (foldr1 (\a b -> [| $a + $b |]) (map varE names)))
