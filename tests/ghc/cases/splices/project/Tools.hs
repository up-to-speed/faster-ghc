{-# LANGUAGE TemplateHaskell #-}
module Tools where

import Inner
import Language.Haskell.TH
import Language.Haskell.TH.Quote
import Language.Haskell.TH.Syntax

-- | The text of a file. The module that uses this has to be compiled again when the file changes.
contents :: FilePath -> Q Exp
contents file = do
  addDependentFile file
  text <- runIO (readFile file)
  stringE text

power :: Int -> Q Exp
power 0 = [| const 1 |]
power n = [| \x -> x * $(power (n - 1)) x |]

-- | The names of a type's constructors
constructors :: Name -> Q Exp
constructors name = do
  info <- reify name
  case info of
    TyConI (DataD _ _ _ _ cons _) -> listE [stringE (nameBase c) | NormalC c _ <- cons]
    _ -> fail (nameBase name ++ " is no data type")

hello :: Q Exp
hello = stringE (greeting ++ replicate width '!')

-- | As an expression the words, and as a declaration a function for each
names :: QuasiQuoter
names = QuasiQuoter
  { quoteExp = listE . map stringE . words
  , quotePat = \text -> litP (stringL text)
  , quoteType = \text -> conT (mkName text)
  , quoteDec = \text -> concat <$> mapM one (words text)
  }
  where
    one w = do
      let name = mkName w
      sequence [sigD name [t| Int |], valD (varP name) (normalB (litE (integerL (fromIntegral (length w))))) []]

twice :: Int -> Code Q Int
twice n = [|| n + n ||]
