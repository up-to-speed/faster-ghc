{-# LANGUAGE GADTs, RankNTypes #-}
-- | Fields with a `forall` in their types. A substitution that meets one looks at all variables in scope, so the pattern checker's copies of existential variables get their numbers then.
module Fields where

data Box n a = Box Int (n (Maybe a, a))

data Step n
  = Fork String ((forall b. Maybe b -> Maybe b) -> Step n) (Int -> Step n)
  | forall a. Write (Box n a) a (Step n)
  | forall a. Mask Bool ((forall b. Maybe b -> Maybe b) -> Maybe a) (a -> Step n)
  | forall a c. Two [a] (forall b. b -> c) (c -> a)
  | forall a. Show a => Shown a (Maybe (Int -> a)) (forall b. [b] -> a)
  | Stop

firstBox :: Step n -> Int
firstBox (Write (Box i _) _ _) = i

masks :: Step n -> Bool
masks (Mask b _ _) = b
masks (Fork _ _ _) = True

nested :: Step n -> Step n -> Int
nested (Two (_ : _) _ _) Stop = 1
nested (Shown _ Nothing _) (Write (Box 3 _) _ Stop) = 2
nested Stop (Mask True _ _) = 3

data Wrapped f where
  Wrap :: (forall r. (a -> r) -> r) -> f a -> Wrapped f
  Bare :: !(Maybe (f Int)) -> Wrapped f

unwrap :: Wrapped Maybe -> Wrapped [] -> Int
unwrap (Wrap _ Nothing) (Bare Nothing) = 0
unwrap (Bare (Just _)) _ = 1
