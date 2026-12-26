{-# LANGUAGE TypeInType, DatatypeContexts #-}
{-# LANGUAGE OverlappingInstances, NoRelaxedPolyRec, NoDoRec #-}
{-# OPTIONS_GHC -fno-warn-auto-orphans -Wno-such-thing -Wmissing-local-sigs #-}
{-# OPTIONS_GHC -Wno-unrecognised-warning-flags -Wnonsense -fcontext-stack=50 -Wno-misplaced-pragmas #-}
-- What GHC says about options, before anything else
module Options where

{-# LANGUAGE Strict #-}

import Data.List (sort)

data Eq a => T a = T a
