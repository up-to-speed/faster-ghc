module IllegalWildcardInConstraint where

f :: Show (Maybe _) => Int -> String
f x = show x

instance Eq _ => Show (a -> b)
