-- flags: -Wimplicit-lift
{-# LANGUAGE TemplateHaskell #-}

module ImplicitLift where

f x = [| x + 1 |]
