{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FunctionalDependencies, NamedFieldPuns, OverloadedRecordDot, OverloadedRecordUpdate, RebindableSyntax #-}
-- Updates with `OverloadedRecordUpdate` in messages: as they are written, not as the calls that they stand for
module DottedUpdates where

import Prelude

class HasField x r a | x r -> a where
  getField :: r -> a
  setField :: r -> a -> r

data Point = Point { x :: Int, y :: Int }
data Line = Line { from :: Point, to :: Point }

instance HasField "x" Point Int where
  getField (Point a _) = a
  setField (Point _ b) a = Point a b
instance HasField "from" Line Point where
  getField (Line a _) = a
  setField (Line _ b) a = Line a b

wrongType, noField, punned, wrongInside :: Line -> Line
wrongType l = l { from.x = 'c' }
noField l = l { from.x = 1, to.x = 2, from.y = 3 }
punned l = l { from.x }
wrongInside l = l { from = l.from { x = True, y } } where y = not l

wrongResult :: Line -> Int
wrongResult l = l { from.x = 1 + 2, from = Point { x = 1, y = 2 } }
