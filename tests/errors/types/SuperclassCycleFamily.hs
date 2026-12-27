{-# LANGUAGE TypeFamilies #-}

module SuperclassCycleFamily where

import Data.Kind

type family F a :: Constraint

class F a => C a
