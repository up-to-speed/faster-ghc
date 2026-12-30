module Marks where

import Far
import Kinds

{-# ANN module "a text about the module" #-}
{-# ANN module (Mark 1 ["the", "module"]) #-}
{-# ANN module "a second text about it" #-}

{-# ANN double (Mark 2 ["twice"]) #-}
{-# ANN double "a text" #-}
{-# ANN double (Mark 3 []) #-}
double :: Int -> Int
double = (* (far + 1))

{-# ANN type Plain None #-}
{-# ANN Plain 'p' #-}
data Plain = Plain | Other
