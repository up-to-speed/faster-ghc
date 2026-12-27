{-# LANGUAGE NoTraditionalRecordSyntax #-}
{-# LANGUAGE GADTs, NamedFieldPuns #-}

module IllegalTraditionalRecords where

data T a where
  MkT :: { x :: a, y, z :: !Int } -> T a

new = MkT { x = 'a', y = 1 }

f a@MkT { x } = \ ~(MkT { y = 2, z = ~n }) -> a { x = n } { y = 3 }
