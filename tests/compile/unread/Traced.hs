-- | What a call stack says about a record's field: its name as the program writes it
module Traced (traced, ended) where

import GHC.Stack (HasCallStack)
import qualified Spans
import Spans (end)

traced :: HasCallStack => Spans.Handler -> IO a -> IO a
traced handler run = do
    Spans.begin handler "run"
    r <- run
    Spans.end handler
    pure r

ended :: Spans.Handler -> IO ()
ended handler = end handler *> Spans.end handler
