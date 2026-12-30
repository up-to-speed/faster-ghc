{-# LINE 1 "LinesBack.hs" #-}
-- | Programs that write tests out of comments put LINE pragmas between the statements of a block, and their numbers can go down again. GHC puts the place of a block
-- together from those of its items, so it ends where the farthest one does. The texts of missing patterns show that.
module LinesBack where

data T = A | B | C

statements :: T -> IO ()
statements A = do
  print 'a'
{-# LINE 90 "LinesBack.hs" #-}
  print 'b'
{-# LINE 40 "LinesBack.hs" #-}
  print 'c'

{-# LINE 100 "LinesBack.hs" #-}
nested :: T -> T -> IO ()
nested A = \t -> do
  print 'a'
  case t of
    A -> do
      print 'b'
{-# LINE 190 "LinesBack.hs" #-}
      print 'c'
{-# LINE 140 "LinesBack.hs" #-}
    B -> print 'd'
  print 'e'

{-# LINE 200 "LinesBack.hs" #-}
bindings :: T -> Char
bindings A = x
  where
    x = y
{-# LINE 290 "LinesBack.hs" #-}
    y = 'y'
{-# LINE 240 "LinesBack.hs" #-}
    z B = 'z'

{-# LINE 300 "LinesBack.hs" #-}
braces :: T -> IO ()
braces A = do {
  print 'a';
{-# LINE 390 "LinesBack.hs" #-}
  print 'b';
{-# LINE 340 "LinesBack.hs" #-}
  print 'c' }

{-# LINE 400 "LinesBack.hs" #-}
elsewhere :: T -> IO ()
elsewhere A = do
  print 'a'
{-# LINE 490 "Other.hs" #-}
  print 'b'
{-# LINE 440 "LinesBack.hs" #-}
  print 'c'

{-# LINE 500 "LinesBack.hs" #-}
farElsewhere :: T -> IO ()
farElsewhere A = do
  print 'a'
{-# LINE 590 "LinesBack.hs" #-}
  print 'b'
{-# LINE 520 "Other.hs" #-}
  print 'c'
{-# LINE 560 "LinesBack.hs" #-}
  print 'd'
{-# LINE 540 "LinesBack.hs" #-}
  print 'e'

{-# LINE 600 "LinesBack.hs" #-}
-- A macro call over several lines leaves the same line number several times, so an operand can end behind the last one.
operands :: Int -> Int
operands n | n > 5 =
{-# LINE 610 "LinesBack.hs" #-}
  1000000 + n *
{-# LINE 610 "LinesBack.hs" #-}
  200000000 + 3 - n *
{-# LINE 610 "LinesBack.hs" #-}
  4 + 5

{-# LINE 620 "LinesBack.hs" #-}
arguments :: Int -> [Int]
arguments n | n > 5 = zipWith3
{-# LINE 630 "LinesBack.hs" #-}
  (\a b c -> a + b * c + 100000)
{-# LINE 630 "LinesBack.hs" #-}
  [1, 2, 3, 4, 5, 6]
{-# LINE 630 "LinesBack.hs" #-}
  [n] []

{-# LINE 640 "LinesBack.hs" #-}
clauses :: T -> T -> Int
clauses A A = 1
{-# LINE 690 "LinesBack.hs" #-}
clauses A B = 2
{-# LINE 650 "LinesBack.hs" #-}
clauses B A = 3

{-# LINE 700 "LinesBack.hs" #-}
guards :: Int -> Int
guards n
  | n > 100 = 1
{-# LINE 790 "LinesBack.hs" #-}
  | n > 50 = 2
{-# LINE 740 "LinesBack.hs" #-}
  | n > 20 = 3

{-# LINE 800 "LinesBack.hs" #-}
choice :: Int -> Int
choice n = case n of
  1 | n > 100 -> 1
{-# LINE 890 "LinesBack.hs" #-}
    | n > 50 -> 2
{-# LINE 840 "LinesBack.hs" #-}
    | n > 20 -> 3

{-# LINE 900 "LinesBack.hs" #-}
patterns :: [T] -> Int
patterns xs = y
  where
    (A :
{-# LINE 990 "LinesBack.hs" #-}
      B :
{-# LINE 940 "LinesBack.hs" #-}
      ys) = xs
    y = length ys

{-# LINE 1000 "LinesBack.hs" #-}
triples :: (T, T, T) -> Int
triples t = case t of
  (,,) x
{-# LINE 1090 "LinesBack.hs" #-}
    A
{-# LINE 1040 "LinesBack.hs" #-}
    z -> length [x, z]
{-# LINE 1050 "LinesBack.hs" #-}
  _ -> 0

{-# LINE 1100 "LinesBack.hs" #-}
top :
{-# LINE 1190 "LinesBack.hs" #-}
  next :
{-# LINE 1140 "LinesBack.hs" #-}
  others = [A, B, A]
