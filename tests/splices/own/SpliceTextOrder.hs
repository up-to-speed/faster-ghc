{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FunctionalDependencies, OverloadedRecordDot, TemplateHaskell, UndecidableInstances #-}
-- GHC makes the text of a string literal when it converts what a splice has made, and that of a type-level string when something first looks at it. Its maps of
-- types stand in the order in which it made the texts, and with them the constants for `Typeable` in the object file. The words stand backwards in the splices,
-- because GHC makes the texts of a splice's own code, too. One literal comes as a list of characters, as `lift` makes it.
module SpliceTextOrder where

import GHC.TypeLits
import Language.Haskell.TH

newtype Labelled (t :: Symbol) = Labelled Int
class Named (s :: Symbol) r t | s r -> t where named :: r -> t

$(do
    let words' = map reverse ["snie", "iewz", "ierd"]
        field n = mkName ("f" ++ n)
        labelled n = AppT (ConT ''Labelled) (LitT (StrTyLit n))
        inst r n = InstanceD Nothing [] (foldl AppT (ConT ''Named) [LitT (StrTyLit n), ConT r, labelled n]) [FunD 'named [Clause [] (NormalB (VarE (field n))) []]]
        record = mkName "Record"
        texts = mkName "texts"
    pure $
        [ DataD [] record [] Nothing [RecC record [(field n, Bang NoSourceUnpackedness NoSourceStrictness, labelled n) | n <- words']] []
        , SigD texts (AppT ListT (ConT ''String))
        , ValD (VarP texts) (NormalB (ListE [LitE (StringL (words' !! 1)), ListE (map (LitE . CharL) (words' !! 0)), LitE (StringL (words' !! 2))])) []
        ] ++ map (inst record) words')

data Person = Person { name :: String, age :: Int }

$(do
    p <- newName "p"
    let fields = map reverse ["ega", "eman"]
    pure
        [ SigD (mkName "about") (AppT (AppT ArrowT (ConT ''Person)) (foldl AppT (TupleT 2) [ConT ''Int, ConT ''String]))
        , FunD (mkName "about") [Clause [VarP p] (NormalB (TupE [Just (GetFieldE (VarE p) f) | f <- fields])) []]
        ])
