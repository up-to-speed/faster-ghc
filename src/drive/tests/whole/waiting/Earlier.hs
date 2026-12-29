-- | `ghc --make` has read what this imports when it comes to the other modules.
module Earlier (counted) where

import Control.Monad.State
import qualified Data.Map as M

counted :: Ord k => [k] -> M.Map k Int
counted ks = execState (mapM_ (\k -> modify (M.insertWith (+) k 1)) ks) M.empty
