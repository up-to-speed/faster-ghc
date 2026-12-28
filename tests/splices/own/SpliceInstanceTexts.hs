{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FunctionalDependencies, TemplateHaskell, UndecidableInstances #-}
-- As in SpliceTextOrder, without string literals: here GHC makes the texts for the names of the instances, the last instance first.
module SpliceInstanceTexts where

import Data.Proxy
import GHC.TypeLits
import Language.Haskell.TH

newtype Finite (n :: Nat) = Finite Int
newtype Labelled (t :: Symbol) = Labelled Int
class Named (s :: Symbol) r t | s r -> t where named :: r -> t

$(do
    let field t n = mkName ("f" ++ nameBase t ++ n)
        finite n = AppT (ConT ''Finite) (LitT (NumTyLit (fromIntegral (length n))))
        labelled n = AppT (ConT ''Labelled) (LitT (StrTyLit n))
        inst r t n = InstanceD Nothing [] (foldl AppT (ConT ''Named) [LitT (StrTyLit n), ConT r, t n]) [FunD 'named [Clause [] (NormalB (VarE (field r n))) []]]
        record r t ns = DataD [] r [] Nothing [RecC r [(field r n, Bang NoSourceUnpackedness NoSourceStrictness, t n) | n <- ns]] [] : map (inst r t) ns
    pure (record (mkName "First") finite (map reverse ["ierd", "snie"]) ++ record (mkName "Second") labelled (map reverse ["snie", "iewz", "ierd"])))

spelled :: [String]
spelled = [symbolVal (Proxy :: Proxy $(litT (strTyLit (reverse "reiv")))), symbolVal (Proxy :: Proxy $(litT (strTyLit (reverse "flowz")))), symbolVal (Proxy :: Proxy $(litT (strTyLit (reverse "fle"))))]
