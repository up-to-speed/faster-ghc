-- A warning about a field in a record update stands at the field.
module Updates (retagged, renumbered, both) where

import Data.Version
import qualified Data.Version as V

retagged :: Version -> Version
retagged v = v { versionBranch = [1], versionTags = ["old"] }

renumbered :: V.Version -> V.Version
renumbered v = v { V.versionTags = V.versionTags v }

both :: Version -> Version
both v =
  v { versionBranch = []
    , versionTags = [] } { versionTags = ["new"] }
