{-# LANGUAGE TemplateHaskell, ImplicitParams #-}

module ImplicitParamsWithOtherBinds where

import Language.Haskell.TH

f = $(letE [ implicitParamBindD "x" [| 1 |]
           , funD (mkName "y") [clause [] (normalB [| 2 |]) []] ]
      (varE (mkName "y")))
