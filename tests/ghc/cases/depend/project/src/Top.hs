{-# LANGUAGE CPP #-}
module Top where
#include "limits.h"
import Deep.Down
import qualified Data.Map
top :: Int
top = down LIMIT
