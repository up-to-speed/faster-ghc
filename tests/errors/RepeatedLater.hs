module RepeatedLater where

other, third :: Int
third = 3

(+++) :: Int -> Int -> Int
a +++ b = a

pair :: Int -> Int -> Int
pair x x = x

nested :: (Int, [Int]) -> Int
nested (y, y : z : z) = y

local :: Int
local = let a = 1; b = 2; a = 3 in a + b

lambda :: Int -> Int -> Int
lambda = \n n -> n

alternatives :: Maybe (Int, Int) -> Int
alternatives m = case m of
  Just (p, p) -> p
  Nothing -> 0

generate :: [Int]
generate = [q | (q, q) <- [(1, 2)]]

bound :: IO Int
bound = do
  (r, r) <- pure (1, 2)
  pure r

unused :: Int -> Int

infix 4 ???

size :: Int
size = 1
size :: Int

{-# INLINE missing #-}
{-# NOINLINE size #-}
{-# INLINE size #-}

poly :: forall a a. a -> a
poly = undefined

data P a a = P a

type T b b = b

class K c c where

local2 :: Int
local2 = s where
  s :: Int
  t :: Int
  s = 3
  s :: Int

localFix :: Int
localFix = 1 <+> 2 where
  infixl 3 <+>
  infixl 4 <+>
  infixl 4 <->
  a <+> b = a

