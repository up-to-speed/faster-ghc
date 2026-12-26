{-# LANGUAGE GeneralizedNewtypeDeriving #-}
{-# OPTIONS_GHC -w -Wunused-imports #-}
-- What GHC says about the options of the command line, whatever the file wants
module Command where

{-# LANGUAGE Strict #-}

import Data.List (sort)

{-# RULES "nothing" id = \x -> x #-}

newtype N = N Int deriving Eq
