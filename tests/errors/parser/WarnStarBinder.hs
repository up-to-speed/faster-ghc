{-# LANGUAGE TypeOperators, TypeFamilies #-}
{-# OPTIONS_GHC -Wno-star-is-type #-}

module WarnStarBinder where

type family (*) a b where { (*) a b = Either b a }
