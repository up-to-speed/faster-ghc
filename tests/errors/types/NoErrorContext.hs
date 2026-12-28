-- flags: -fno-show-error-context -dsuppress-module-prefixes
-- Without where the type checker was, and names without their modules
module NoErrorContext where

import qualified Data.Map as M

keys :: M.Map Int Bool -> [Bool]
keys m = M.keys m
