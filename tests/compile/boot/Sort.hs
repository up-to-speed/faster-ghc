module Sort where
import GHC.Generics (Generic)
import Variable (Name)

data Sort = Star | Named Name | Arrow Sort Sort deriving (Generic, Show)
