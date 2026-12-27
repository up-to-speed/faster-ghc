{-# LANGUAGE RankNTypes #-}
module PolytypeArguments where

import Control.Monad.ST (ST, runST)

apply :: (forall a. a -> a) -> Int
apply f = f 3

empty :: [Int]
empty = map apply []

newtype Handler = Handler { handle :: forall a. Show a => a -> String }

handlerless :: Maybe Handler
handlerless = Handler <$> Nothing

run :: a -> Int
run = runST . const (return 1)

pass = ($ id) apply

inside f = map (\x -> apply x) f
