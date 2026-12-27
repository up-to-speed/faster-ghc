{-# LANGUAGE TemplateHaskell #-}
-- | A splice of declarations: the message stands at the start of the file.
module SpliceDeclarations where

import Language.Haskell.TH

data T = T

$(reify ''T >>= \info -> case info of
    TyConI (DataD _ _ _ _ [_, _] _) -> pure []
    _ -> error ("not two constructors: " ++ pprint info))

after :: Int
after = 1
