{-# LANGUAGE TemplateHaskell #-}
-- | What `recover` drops isn't told.
module SpliceRecovers where

import Language.Haskell.TH

one, two :: Int
one = $(recover [| 1 |] (reportError "dropped" >> fail "dropped, too"))
two = $(recover (fail "told") (reify (mkName "nowhere") >> [| 2 |]))
