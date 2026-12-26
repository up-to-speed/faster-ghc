{-# LANGUAGE TemplateHaskell #-}
-- | Splices that call libraries, so that no quotes are needed.
module Main (main) where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax (lift)

three :: Int
three = $(litE (integerL (1 + 2)))

pair :: (Int, String)
pair = $(tupE [lift (length "four"), stringE "five"])

$(do
    x <- newName "x"
    let body = infixE (Just (varE x)) (varE (mkName "+")) (Just (varE x))
    pure <$> funD (mkName "double") [clause [varP x] (normalB body) []])

swap' :: $(conT (mkName "Int")) -> $(appT listT (conT (mkName "Char"))) -> (String, Int)
swap' a b = $(lamE [varP (mkName "p"), varP (mkName "q")] (tupE [varE (mkName "q"), varE (mkName "p")])) a b

isThree :: Int -> Bool
isThree $(litP (integerL 3)) = True
isThree _ = False

fmap concat (mapM (\n -> sequence [valD (varP (mkName ("v" ++ show n))) (normalB (litE (integerL n))) []]) [1 .. 4])

main :: IO ()
main = do
  print three
  print pair
  print (double 21)
  print (swap' 1 "one")
  print (map isThree [1 .. 4])
  print (v1 + v2 + v3 + v4)
