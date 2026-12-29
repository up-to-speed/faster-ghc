-- | Looks for an instance at a synonym of another module. Of the axiom in its cast, which comes from a third one, only the name is known by then.
module Clock where

import Ratios
import Seconds

second :: Time Second -> String
second t = name t
