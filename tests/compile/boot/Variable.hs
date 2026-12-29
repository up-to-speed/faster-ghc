module Variable (Variable (..), Id, Name) where
import GHC.Generics (Generic)
import Label
import {-# SOURCE #-} Term (Term)
import {-# SOURCE #-} Sort (Sort)

data Variable a = Bound { label :: !(Label a), sort :: Sort } | Free { label :: !(Label a), sort :: Sort }
  deriving (Show, Generic)
type Id = Variable Term
type Name = Variable Sort
