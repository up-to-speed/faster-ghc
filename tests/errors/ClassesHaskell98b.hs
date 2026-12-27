{-# LANGUAGE Haskell98 #-}
module ClassesHaskell98b where

class N where
  nothing :: Int

class D a where
  only :: Eq a => a -> a

instance D Int where
  only x = x
