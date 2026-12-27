{-# LANGUAGE NamedWildCards #-}

module IllegalWildcards where

data A = MkA _a

class _ => C a

data B = MkB (Maybe _)
