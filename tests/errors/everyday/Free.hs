{-# LANGUAGE DeriveFunctor #-}
module Free where

data Free f a = Pure a | Free (f (Free f a))

instance Functor f => Functor (Free f) where
  fmap f (Pure a) = Pure (f a)
  fmap f (Free x) = Free (fmap f x)

instance Functor f => Applicative (Free f) where
  pure = Pure
  Pure f <*> x = fmap f x
  Free f <*> x = Free (fmap (<*> x) f)

instance Monad (Free f) where
  Pure a >>= k = k a
  Free x >>= k = Free (fmap (>>= k) x)

data Op k = Say String k | Ask (String -> k) deriving Functor

lift' :: Functor f => f a -> Free f a
lift' = Free . fmap Free

say :: String -> Free Op ()
say s = lift' (Say s)

ask :: Free Op String
ask = lift' (Ask id)

run :: Free Op a -> IO a
run (Pure a) = return a
run (Free (Say s k)) = putStrLn s >> k
run (Free (Ask k)) = getLine >>= run k

prog :: Free Op ()
prog = do
  name <- ask
  putStrLn name
  say name name
