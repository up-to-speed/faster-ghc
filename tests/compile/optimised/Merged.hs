{-# OPTIONS_GHC -O #-}
-- | Three times the same function, which the optimizer makes from 'stop'. Its coercion has casts below a @forall@.
module Merged (Process (..), one, two, three, four) where

import Control.Exception (bracket)
import Control.Monad.IO.Class (MonadIO (..))

data Process a b = Process { left :: a, cleanup :: IO (), right :: b }

stop :: MonadIO m => Process a b -> m ()
stop = liftIO . cleanup

one, two, three, four :: IO (Process a b) -> (Process a b -> IO c) -> IO c
one before = bracket before stop
two before f = bracket before stop (\p -> f p <* print 'a')
three before f = bracket before stop (\p -> f p <* print 'b')
four before f = bracket before stop (\p -> print 'c' *> f p)
