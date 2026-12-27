{-# LANGUAGE DataKinds #-}
module ParseConTick where

data T = 'MkT | ' MkU Int | '(:|) Int

data P a b = a ':> b | a ' :>$ b | Maybe a '`MkP` b

data N a = a :+ Int :+ Bool

newtype M a = 'M { unM :: a }
