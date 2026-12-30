{-# LANGUAGE TemplateHaskell #-}
-- | Code in C and C++ between Haskell: each piece becomes a function in the module's object file, and a foreign import that the splice adds calls it.
module Quotes (c, cxx, pieces, counted) where

import Data.Int (Int32)
import Language.Haskell.TH
import Language.Haskell.TH.Syntax

c, cxx :: String -> Q Exp
c = calling LangC ""
cxx = calling LangCxx "extern \"C\" "

calling :: ForeignSrcLang -> String -> String -> Q Exp
calling language before body = do
  n <- maybe 0 id <$> getQ
  putQ (n + 1 :: Int)
  m <- loc_module <$> location
  let f = "piece_" ++ m ++ "_" ++ show n
  addForeignSource language ("#include \"words.h\"\n" ++ before ++ "int " ++ f ++ "(int x) { return " ++ body ++ "; }\n")
  name <- newName f
  d <- forImpD cCall unsafe f name [t| Int32 -> Int32 |]
  addTopDecls [d]
  varE name

-- | A function with its type, both added, and what it gives for a number. Its name is another one for each `n`: GHC refuses two of the same name.
counted :: Integer -> Q Exp
counted n = do
  f <- newName ("counted" ++ show n)
  x <- newName "x"
  addTopDecls [SigD f (AppT (AppT ArrowT (ConT ''Integer)) (ConT ''Integer)), FunD f [Clause [VarP x] (NormalB (InfixE (Just (VarE x)) (VarE '(*)) (Just (LitE (IntegerL n))))) []]]
  [| $(varE f) 7 |]

-- | At the end of the module: how many pieces of code it has.
pieces :: String -> Q [Dec]
pieces name = [] <$ addModFinalizer (do
  n <- maybe 0 id <$> getQ
  addForeignSource LangC ("int " ++ name ++ "(void) { return " ++ show (n :: Int) ++ "; }\n"))
