{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -haddock #-}
module SpliceOddNames where
-- A name that a splice only looks up may be one that no program can have. It isn't found, and the splice goes on.
import Language.Haskell.TH
import Language.Haskell.TH.Syntax

empty, number, words2, keyword :: Bool
empty = $(recover [| False |] (reify (mkName "") >> [| True |]))
number = $(recover [| False |] (reify (mkName "1x") >> [| True |]))
words2 = $(recover [| False |] (reifyFixity (mkName "two words") >> [| True |]))
keyword = $(recover [| False |] (reifyType (mkName "case") >> [| True |]))

documented :: Maybe String
documented = $(recover [| Nothing |] (getDoc (DeclDoc (mkName "")) >>= lift))
