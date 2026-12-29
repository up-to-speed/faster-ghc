{-# LANGUAGE TemplateHaskell #-}
-- | Splices that ask the same several times. The second answer about a class takes more numbers than the third: it reads the types of instances that came with interface files
-- opened for the answers before. The first question about a constructor's fields makes its wrapper.
module SpliceAsksAgain where
import GHC.Real (Ratio (..))
import Language.Haskell.TH (reify, reifyConStrictness)

$(do { mapM_ reify (concat (replicate 3 [''Eq, ''Read, ''Show])); return [] })

$(do { mapM_ reify (concat (replicate 3 [''Maybe, ''Functor, ''Either, ''Traversable])); return [] })

$(do { mapM_ reify (replicate 4 ''Ratio); mapM_ reifyConStrictness (replicate 3 '(:%)); return [] })

later :: [Int] -> Int -> [Int]
later xs n = let { k = n + 1; g y = y * k } in map g xs
