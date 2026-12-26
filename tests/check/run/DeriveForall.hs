{-# LANGUAGE DeriveFunctor, RankNTypes #-}
-- The functor `f` comes from the field's own context.
module Main where

import Data.Functor.Const (Const (..))
import Data.Functor.Identity (Identity (..))

newtype Bazaar a b t = Bazaar { runBazaar :: forall f. Applicative f => (a -> f b) -> f t }
  deriving Functor

newtype Pick g t = Pick (forall x. g x -> Maybe (g t)) deriving Functor

pair :: Bazaar Int Int (Int, Int)
pair = Bazaar (\k -> (,) <$> k 1 <*> k 2)

main :: IO ()
main = do
  print (runIdentity (runBazaar (fmap fst pair) (Identity . (+ 10))))
  print (getConst (runBazaar (fmap snd pair) (\x -> Const [x])))
  let Pick f = fmap show (Pick (\xs -> if null xs then Nothing else Just [1 :: Int, 2]))
  print (f "abc", f "")
