{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE ViewPatterns #-}
{-# OPTIONS_GHC -fenable-th-splice-warnings -Wincomplete-patterns -Wunused-matches -Wtype-defaults #-}
module Main (main) where

import Control.Exception
import Language.Haskell.TH

-- A `LINE` pragma among declarations inside changes the place of what comes after it, but not that of the expression around it.
inCase :: Maybe Int -> Int
inCase = $(do
  x <- newName "x"
  y <- newName "y"
  pure (LamE [VarP x] (CaseE (VarE x) [Match (ConP 'Just [] [VarP y]) (NormalB (VarE y)) [PragmaD (LineP 100 "Inner.hs")]])))

inLambda :: Maybe Int -> Int
inLambda = $(do
  y <- newName "y"
  z <- newName "z"
  pure (LamE [ConP 'Just [] [VarP y]] (LetE [PragmaD (LineP 200 "Inner.hs"), ValD (VarP z) (NormalB (VarE y)) []] (VarE z))))

inOperators :: Maybe Int -> Int
inOperators = $(do
  x <- newName "x"
  y <- newName "y"
  let part n = CaseE (VarE x) [Match (ConP 'Just [] [VarP y]) (NormalB (VarE y)) [PragmaD (LineP n "Inner.hs")]]
  pure (LamE [VarP x] (InfixE (Just (part 300)) (VarE '(+)) (Just (UInfixE (part 400) (VarE '(*)) (UInfixE (part 500) (VarE '(-)) (part 600)))))))

inView :: Maybe Int -> Int
inView = $(do
  y <- newName "y"
  let same = LetE [PragmaD (LineP 700 "Inner.hs")] (VarE 'id)
  pure (LamE [ViewP same (ConP 'Just [] [VarP y])] (VarE y)))

inGuards :: Maybe Int -> Int
inGuards = $(do
  x <- newName "x"
  let guard n = LetE [PragmaD (LineP n "Inner.hs")] (ConE 'False)
  pure (LamE [VarP x] (MultiIfE [(NormalG (guard 800), LitE (IntegerL 1)), (NormalG (guard 900), LitE (IntegerL 2))])))

main :: IO ()
main = mapM_ (\f -> try (evaluate (f Nothing)) >>= \r -> either (\e -> print (e :: PatternMatchFail)) print r) [inCase, inLambda, inOperators, inView, inGuards]
