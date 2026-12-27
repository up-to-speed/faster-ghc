{-# LANGUAGE TypeApplications, TypeFamilies #-}
-- | A module without optimization that imports optimized ones: it takes from their interface files only what GHC takes at @-O0@.
module Plain (summary, Local(..), boxes, evaluated) where

import Consumers
import Control.DeepSeq (rnf)
import Families
import Later
import Primitive (Handle'(..), handler, ratio, spin)
import Steady (untilStable, zipKeep)
import Streams

data Local = Local { localName :: Name, localArray :: Array Int }

instance Weighted Local where weight (Local n a) = length (unName n) + size a
instance Eq Local where Local a _ == Local b _ = a == b
instance Show Local where show = unName . localName

summary :: Int -> IO String
summary n = handler (pure (report "locals" [table n == table n] ++ show (squares n, pairs [n], swap3 (mapA (const (table n)) (table n))))) (\e -> pure (show e))

boxes :: [Local] -> Either String [Local]
boxes l = largest [l, [Local (Name "last") (fromListA (concatMap (smap (+ 1) . sfilter even . pure . size . localArray) l))]]

instance Eq (Array Int) where a == b = sumA a == sumA b

evaluated :: Blob -> Int -> ()
evaluated b n = case untilStable (`div` 2) (< 3) n of { 0 -> rnf b; k -> rnf (blobName b) `seq` spin (Open k True) `seq` zipKeep @Int (+) k 1 [] `seq` corners (Line k k) `seq` ratio k `seq` () }
