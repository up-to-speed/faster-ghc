{-# LANGUAGE Arrows, BangPatterns, LambdaCase #-}
-- | Every kind of command in arrow notation, for machines, functions and `Kleisli`.
module Arrows where

import Control.Arrow
import qualified Control.Category as C

-- | A machine: what it makes of an input, and the machine that comes next.
newtype Auto a b = Auto {step :: a -> (b, Auto a b)}

instance C.Category Auto where
  id = Auto (\a -> (a, C.id))
  Auto g . Auto f = Auto (\a -> let { (b, f') = f a; (c, g') = g b } in (c, g' C.. f'))

instance Arrow Auto where
  arr f = Auto (\a -> (f a, arr f))
  first (Auto f) = Auto (\(a, c) -> let (b, f') = f a in ((b, c), first f'))

instance ArrowChoice Auto where
  left (Auto f) = Auto (\case { Left a -> let (b, f') = f a in (Left b, left f'); Right c -> (Right c, left (Auto f)) })

instance ArrowLoop Auto where
  loop (Auto f) = Auto (\b -> let { ((c, d), f') = f (b, d) } in (c, loop f'))

delay :: a -> Auto a a
delay x = Auto (\y -> (x, delay y))

total :: Num a => Auto a a
total = go 0 where go n = Auto (\x -> let n' = n + x in n' `seq` (n', go n'))

-- Statements

counter :: Auto Bool Int
counter = proc reset -> do
  rec let next = if reset then 0 else n + 1
      n <- delay 0 -< next
  returnA -< next

swapped :: ArrowLoop a => a (b, [c]) d -> a (b, c) (d, b)
swapped f = proc (b, first_) -> do
  rec (x, c) <- arr (\(p, ~(q, _)) -> (p, q)) -< (y, (first_ : x, b))
      let y = take 2 x
      z <- returnA -< c
  d <- f -< (b, x ++ z)
  returnA -< (d, b)

mean :: Auto Double (Double, Int)
mean = proc x -> do
  t <- total -< x
  !n <- total -< 1
  let m = t / fromIntegral n
      label | m > 10 = "big"
            | otherwise = "small"
  _ <- arr length -< label
  delay () -< ()
  ~(a, _) <- returnA -< (m, n)
  returnA -< (a, length label)

-- Choices

route :: [(Int, String)] -> Auto (Either Int (Maybe String)) String
route table = proc e -> case e of
  Left n
    | even n -> returnA -< show (half n)
    | n > 100, Just s <- name -> do
        k <- total -< n
        returnA -< s ++ show k
    where half = (`div` 2)
          name = lookup n table
  Left _ -> returnA -< "odd"
  Right (Just s@(c : _)) ->
    if c == 'x' then returnA -< s else do
      k <- total -< length s
      returnA -< replicate k c
  Right _ -> returnA -< ""

pick :: ArrowChoice a => a (Maybe b, Int) (Either b Int)
pick = proc (m, n) -> (\case { Just b -> returnA -< Left b; Nothing -> returnA -< Right n }) m

pickBoth :: ArrowChoice a => a (Maybe b, Int) (Either b Int)
pickBoth = proc (m, n) -> (\cases { (Just b) 0 -> returnA -< Left b; _ k | k > 1 -> returnA -< Right k; _ _ -> returnA -< Right 0 }) m n

never :: ArrowChoice a => a Bool Int
never = proc b -> let { x = not b; y = if x then 1 else 2 } in if x && b then returnA -< y else arr (+ 1) -< y

-- Operators on commands, and commands that take arguments

untilA :: ArrowChoice a => a (e, s) () -> a (e, s) Bool -> a (e, s) ()
untilA body cond = proc x -> do
  done <- cond -< x
  if done then returnA -< () else do
    body -< x
    untilA body cond -< x

loops :: ArrowChoice a => a Int () -> a Int Bool -> a (Int, Int) ()
loops f g = proc (x, y) -> (| untilA (f -< x + y) (g -< x) |)

handleA :: Kleisli (Either String) (e, s) c -> Kleisli (Either String) (e, (String, s)) c -> Kleisli (Either String) (e, s) c
handleA (Kleisli f) (Kleisli g) = Kleisli (\(e, s) -> either (\m -> g (e, (m, s))) Right (f (e, s)))

safely :: Kleisli (Either String) Int Int -> Kleisli (Either String) (Int, Int) Int
safely f = proc (x, d) -> (| handleA (f -< x) (\m -> returnA -< d + length m) |)

both :: Kleisli [] Int Int
both = proc x -> (returnA -< x) <+> do { y <- Kleisli (enumFromTo 0) -< x; returnA -< y * x } <+> (returnA -< -1)

applied :: ArrowApply a => a (a Int b, Int) (b, a Int b)
applied = proc (f, x) -> do
  b <- f -<< x + 1
  c <- (\y z -> f -<< y - z) x 2
  returnA -< (if x > 0 then b else c, f)

plain :: (Int, Int) -> Int
plain = proc p@(x, y) -> do { z <- uncurry (+) -< p; (subtract x) -<< z * y }
