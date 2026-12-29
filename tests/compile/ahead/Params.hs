{-# LANGUAGE StrictData #-}
-- | To see how it stores the field, GHC looks inside `Group`, and only that opens the interface of the module with the instance for `Point Round`. It goes by the
-- instances that it knew when it came to this declaration, so it doesn't look what `Point Round` is.
module Params where

import Group

data Params = Params Group Group
