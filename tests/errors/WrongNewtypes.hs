module WrongNewtypes where

newtype A = A Int Int
newtype B = B
newtype C a = Show a => C a
newtype D = forall a. D a
newtype E = E !Int
newtype F = F {}
newtype G a where
  G :: Int -> G Int
newtype H = H { one :: Int, two :: Int }
