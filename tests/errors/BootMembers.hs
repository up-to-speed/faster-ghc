-- needs: BootMembers.hs-boot BootMembersUser.hs
module BootMembers (Class (one), Sum, Rec (Rec, first), function) where
import BootMembersUser
class Class a where
  one, two :: a
data Sum = A | B
data Rec = Rec { first :: Int, second :: Bool }
function :: Num a => a -> a
function = id
