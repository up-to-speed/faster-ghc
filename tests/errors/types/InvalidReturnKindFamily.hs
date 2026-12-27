{-# LANGUAGE TypeFamilies #-}

module InvalidReturnKindFamily where

import Data.Kind

data family F a :: Constraint
