{-# LANGUAGE FunctionalDependencies #-}
module FunctionalDeps where

class Has s a | s -> a where
  get :: s -> a

data Env = Env Int String

instance Has Env Int where
  get (Env n _) = n

instance Has Env String where
  get (Env _ s) = s

data Other = Other

instance Has Other Bool where
  get _ = True

used :: Other -> Int
used o = get o + 1

usedToo :: Other -> String
usedToo o = get o

class Monad m => MonadLog w m | m -> w where
  tell :: w -> m ()

twice :: (MonadLog String m, MonadLog Int m) => m ()
twice = tell "a" >> tell (3 :: Int)
