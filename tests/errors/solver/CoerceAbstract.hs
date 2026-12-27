module CoerceAbstract where

import Data.Coerce
import Data.Map (Map)
import Data.IORef

f :: IORef Int -> Maybe Int
f = coerce
