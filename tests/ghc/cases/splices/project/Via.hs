{-# LANGUAGE DerivingVia, TemplateHaskell #-}
module Via (via, viaAny) where

import Language.Haskell.TH

-- | Derives a class by way of 'Maybe', for a type variable with a made-up name
via :: Name -> Name -> Q [Dec]
via cls con = do
    b <- newName "b"
    let inner = AppT (ConT ''Maybe) (VarT b)
    pure [StandaloneDerivD (Just (ViaStrategy inner)) [AppT (ConT cls) inner] (AppT (ConT cls) (AppT (ConT con) (VarT b)))]

viaAny :: Name -> Name -> Q [Dec]
viaAny cls con = do
    b <- newName "b"
    pure [StandaloneDerivD (Just AnyclassStrategy) [AppT (ConT cls) (VarT b)] (AppT (ConT cls) (AppT (ConT con) (VarT b)))]
