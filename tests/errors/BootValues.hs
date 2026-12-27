-- needs: BootValues.hs-boot BootValuesUser.hs
module BootValues (Thing (..), Partly (Partly), same, different, general, (<+>), other) where
import BootValuesUser

data Thing = Thing { field :: Int }
data Hidden = Hidden
data Partly = Partly Int | More
instance Eq Thing where
  _ == _ = True
same :: Int -> Int
same = used
different :: Int -> Int
different = id
general :: Int -> Int
general = id
hidden :: Int
hidden = 1
(<+>) :: Int -> Integer
(<+>) = toInteger
other :: Bool
other = True
