{-# LANGUAGE Haskell2010, Safe, GeneralizedNewtypeDeriving #-}
{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -Winferred-safe-imports #-}
-- What a safe module may not use, and an import whose safety GHC found out itself.
module Checked (keep) where

import safe Safely ()
import Trusted ()

keep :: Int -> Int
keep x = x
{-# NOINLINE keep #-}
{-# RULES "keep" forall x. keep (keep x) = x;
          "keep/2" forall x. keep (x + 1) = x #-}
