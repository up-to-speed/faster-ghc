{-# LANGUAGE TypeOperators, TypeFamilies #-}

module StarInHead where

type family (a * b) where { a * b = a }
