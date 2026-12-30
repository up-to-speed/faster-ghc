{-# LANGUAGE GADTs, PolyKinds, RankNTypes, TemplateHaskell #-}
-- | GHC numbers the type variables of a reified constructor from 0 again for each constructor. So one number stands for several names, each with its own text.
module SpliceReifiedNames where

import Language.Haskell.TH

data Step m a where
  First :: b -> Step m b
  Second :: f Int -> n -> Step m Int
  Third :: Maybe c -> (c, d) -> Step m (d, c)
  Fourth :: (Show e, Ord g) => g -> (forall h. h -> e) -> Step m g

$(do TyConI (DataD _ _ _ _ cons _) <- reify ''Step
     let made (ForallC vars context (GadtC names fields result)) =
           concat [ [SigD v (ForallT vars context (foldr (AppT . AppT ArrowT . snd) result fields)), ValD (VarP v) (NormalB (ConE n)) []]
                  | n <- names, let v = mkName ("make" ++ nameBase n) ]
         made _ = []
     pure (concatMap made cons))
