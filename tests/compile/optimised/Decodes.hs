{-# OPTIONS_GHC -O #-}
{-# OPTIONS_GHC -Wall #-}
-- | Whether anything can be in a strict argument: a @COMPLETE@ pragma of an imported module is about another type, so nobody looks at its patterns.
module Decodes (strictly, both, Code) where

import Codes (Code)

strictly :: Maybe a -> Int -> [Int] -> [Int]
strictly !_ n ns = map (+ n) ns

both :: Either a b -> Ordering -> [Int] -> [Int]
both !_ !_ ns = map (\n -> n * length ns) ns
