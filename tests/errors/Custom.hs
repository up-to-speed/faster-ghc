{-# LANGUAGE DataKinds, UndecidableInstances, FlexibleContexts #-}
module Custom where

import GHC.TypeLits
import GHC.TypeError (Unsatisfiable)

instance TypeError ('Text "Functions such as " ':<>: 'ShowType (a -> b) ':<>: 'Text " have no text." ':$$: 'Text "Apply them first.") => Show (a -> b) where
  show = undefined

text :: String
text = show not

class Safe a
instance TypeError ('Text "not safe") => Safe Int

check :: Safe a => a -> ()
check _ = ()

checked :: ()
checked = check (3 :: Int)

never :: Unsatisfiable ('Text "no way: " ':<>: 'ShowType a) => a -> a
never x = x

done :: Bool
done = never True
