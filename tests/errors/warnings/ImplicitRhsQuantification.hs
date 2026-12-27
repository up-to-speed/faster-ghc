-- flags: -Wimplicit-rhs-quantification
{-# LANGUAGE DataKinds #-}

module ImplicitRhsQuantification where

type T = 'Nothing :: Maybe a
