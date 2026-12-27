module NonCanonicalMonad where

newtype I a = I a

instance Functor I where
  fmap f (I a) = I (f a)

instance Applicative I where
  pure = return
  I f <*> I a = I (f a)
  (*>) = (>>)

instance Monad I where
  return = I
  I a >>= f = f a
  I _ >> b = b
