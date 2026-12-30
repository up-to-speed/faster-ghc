{-# LANGUAGE TypeFamilies, TypeOperators #-}
{-# OPTIONS_GHC -Wno-star-is-type -fwrite-ide-info #-}
-- `*` can be bound in parentheses, although it means `Type`.
module StarBinder (type (StarBinder.*), Times (..)) where

type family (*) a b where { (*) a b = Either b a }

data Times a b = Times a b
