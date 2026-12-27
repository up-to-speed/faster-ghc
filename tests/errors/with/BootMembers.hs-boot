module BootMembers (Class (..), Sum (..), Rec (..), function) where
class Class a where
  one, two :: a
data Sum = A | B
data Rec = Rec { first :: Int, second :: Bool }
function :: Int -> Int
