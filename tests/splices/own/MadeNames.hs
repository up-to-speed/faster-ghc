{-# LANGUAGE DuplicateRecordFields, TemplateHaskell #-}
{-# OPTIONS_GHC -haddock #-}
-- | Names that only splices have. The interface file shows what belongs to a type in the order in which GHC first met the texts.
module MadeNames (module MadeNames) where

import Language.Haskell.TH

-- | Strings of the splice are compiled before it runs, those of a @do@ from the last statement on.
$(do
    let field n = (mkName n, Bang NoSourceUnpackedness NoSourceStrictness, ConT ''Int)
    barn <- pure (RecC (mkName "Barn") [field "wolf", field "cow"])
    yard <- pure (RecC (mkName "Yard") [field "wolf", field "ant"])
    pure [DataD [] (mkName "Zoo") [] Nothing [barn, yard] []])

-- | Other names are met in what the splice gives.
$(do
    let field n = (mkName (reverse n), Bang NoSourceUnpackedness NoSourceStrictness, ConT ''Int)
        name s = mkName (concat [s, "Two"])
    pure [DataD [] (name "Zoo") [] Nothing [RecC (name "Yard") [field "kay", field "god"], RecC (name "Barn") [field "taog", field "kay"]] []])

-- | Two types with a field of the same name
$(do
    let field n = (mkName n, Bang NoSourceUnpackedness NoSourceStrictness, ConT ''Int)
        type_ t c = DataD [] (mkName t) [] Nothing [RecC (mkName c) [field "size", field ("of" ++ c)]] []
    pure [type_ "Upper" "Zinc", type_ "Lower" "Iron"])

-- | A class
$(pure [ClassD [] (mkName ("Wea" ++ "ther")) [PlainTV (mkName "a") BndrReq] [] [SigD (mkName (n ++ "Of")) (AppT (AppT ArrowT (VarT (mkName "a"))) (ConT ''Int)) | n <- ["wind", "rain", "sun"]]])

-- | 'windOf' is in scope, and so are 'ofZinc' and 'ofIron'.
instance Weather Bool where
  windOf = fromEnum
  rainOf _ = 1
  sunOf = const 2
