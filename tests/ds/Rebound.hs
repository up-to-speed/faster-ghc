{-# LANGUAGE GHC2021, MonadComprehensions, OverloadedLabels, OverloadedLists, ParallelListComp, RebindableSyntax, TransformListComp, TypeFamilies #-}
{-# LANGUAGE ApplicativeDo, DataKinds, NPlusKPatterns, QualifiedDo, Strict #-}
-- | Syntax that calls functions of the module's choice, and strict patterns everywhere. Never run, only compiled.
module Rebound where

import Prelude
import Control.Applicative (liftA2)
import Control.Monad (join)
import Control.Monad.Zip (MonadZip (..))
import Data.String (IsString (..))
import GHC.Exts (IsList (..), groupWith, the)
import GHC.OverloadedLabels (IsLabel (..))

newtype Name = Name String deriving (Eq)
instance IsString Name where { fromString = Name }
instance IsLabel "here" Name where { fromLabel = Name "here" }

ifThenElse :: Bool -> a -> a -> a
ifThenElse c a b = case c of { True -> a; False -> b }

choose :: Int -> Int
choose 0 = 1
choose (n + 2) = if n > 3 then -n else 4
choose _ = 5

label :: Name
label = #here

set :: IsList l => (Item l ~ Int) => l
set = [1, 2, 3]

range :: [Int] -> [Int]
range [1, 2] = [4 .. 9]
range [] = [1, 3 .. 9]
range _ = []

both :: Monad m => m Int -> m (Int, Int)
both xs = [(x, z) | x <- xs, let z = x + 1]

joined :: MonadZip m => m Int -> m Int -> m (Int, Int)
joined xs ys = [(x, y) | x <- xs | y <- ys]

independent :: IO Int
independent = do
  x <- pure 1
  y <- pure 2
  let z = x + y
  pure (z + 1)

strictly :: (Int, Int) -> Int -> Int
strictly p n = let { q = n + 1; (a, b) = p; ~lazy = undefined } in (\(c, d) -> a + b + q + c + d) (1, 2)
