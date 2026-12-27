{-# LANGUAGE TemplateHaskell #-}
-- | What can't stand behind `where`
module SpliceWhereBody where

import Language.Haskell.TH

return <$> funD (mkName "answer")
  [ clause [] (normalB (litE (integerL 1)))
      [ classD (pure []) (mkName "Shape") [plainTV (mkName "a")] [] []
      , standaloneDerivD (pure []) [t| Show (Int -> Int) |]
      ]
  ]
