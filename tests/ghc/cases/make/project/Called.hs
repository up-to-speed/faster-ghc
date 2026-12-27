{-# LANGUAGE CPP #-}
module Called where

import GHC.Stack

here :: HasCallStack => String
here = prettyCallStack callStack

called :: [String]
called = [here, __FILE__]
