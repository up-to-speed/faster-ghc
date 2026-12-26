{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -haddock #-}
-- | Comments around splices. Of a splice's declarations the first one gets them.
module Documented (module Documented, made1) where

import Language.Haskell.TH

-- | Before a splice without brackets, which makes 'made1' and 'made2'
pure (concat [[SigD n (ConT ''Int), ValD (VarP n) (NormalB (LitE (IntegerL i))) []] | (n, i) <- [(mkName "made1", 1), (mkName "made2", 2)]])
-- ^ After it: 'made2' is there, 'later' isn't yet.

-- | Between splices: 'made1', 'later' and 'Made'
between
  :: Int -- ^ a number
  -> Int
between = (+ made1)

-- * A heading

-- | Before a type from a splice
$(pure [DataD [] (mkName "Made") [] Nothing [NormalC (mkName "Made") [], RecC (mkName "MadeToo") [(mkName "field", Bang NoSourceUnpackedness NoSourceStrictness, ConT ''Int)]] []])

-- | 'Made' and 'field' are in scope, and so is 'quoted'.
later :: $(conT ''Int) -- ^ of a type from a splice
later = $([| 3 |])

-- $chunk
-- a comment with a name

-- | Comments in quotes belong to nothing.
quoted :: Q [Dec]
quoted = [d|
  -- | inside
  inner :: Int -- ^ too
  inner = 1
  |]

-- | The same for classes and instances
$(do
    let c = mkName "Classy"
    a <- newName "a"
    pure
      [ ClassD [] c [PlainTV a BndrReq] [] [SigD (mkName "method") (AppT (AppT ArrowT (VarT a)) (ConT ''Int))]
      , InstanceD Nothing [] (AppT (ConT c) (ConT ''Int)) [ValD (VarP (mkName "method")) (NormalB (VarE 'id)) []]
      ])

-- | An instance of 'Classy' for 'Bool'
instance Classy Bool where
  method = fromEnum
