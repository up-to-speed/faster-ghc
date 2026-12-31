module Spans (Handler (..), silent) where

import GHC.Stack (HasCallStack, callStack, prettyCallStack)

data Handler = Handler
    { begin :: HasCallStack => String -> IO ()
    , end :: HasCallStack => IO ()
    }

silent :: Handler
silent = Handler { begin = \name -> putStrLn (name ++ prettyCallStack callStack), end = pure () }
