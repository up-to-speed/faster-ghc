{-# LANGUAGE TemplateHaskell #-}

module TypedTHWithPolyType where

f :: (forall a. a -> a) -> ()
f = $$( [|| \_ -> () ||] )
