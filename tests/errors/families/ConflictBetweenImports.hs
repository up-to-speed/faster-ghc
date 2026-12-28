-- needs: FamilyOpen.hs FamilyOfLists.hs FamilyOfStrings.hs
-- Neither instance is of this module, and an interface has no lines: GHC names only their modules.
module ConflictBetweenImports where

import FamilyOfLists
import FamilyOfStrings
