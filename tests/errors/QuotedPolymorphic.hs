{-# LANGUAGE TemplateHaskellQuotes, RankNTypes, ScopedTypeVariables #-}
module QuotedPolymorphic where

typed = \(y :: forall a. a -> a) -> [|| y ||]

untyped = \(y :: forall a. a -> a) -> [| y 'c' |]

inside = \(f :: forall a. [a] -> Int) xs -> [|| 1 + f xs ||]
