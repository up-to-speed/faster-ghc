-- needs: OldModule.hs WarnedModule.hs
module DeprecatedModule where

import OldModule
import WarnedModule

f, g :: Int
f = old
g = warned
