-- | Cost centres of functions, which are there without `-prof`, too: a constant or a thunk with one gets no short form.
module Centres where
import Data.Char (toUpper)

data R = R { one :: Int, two :: [Int], three :: R } | N

{-# SCC whole #-}
whole :: Maybe Int
whole = Just 1

{-# SCC pair "a-pair" #-}
pair :: (Int, Bool)
pair = (3, True)

{-# SCC shout #-}
shout :: String -> String
shout = map toUpper . reverse

{-# SCC alias #-}
alias :: String -> String
alias = shout

{-# SCC nothing #-}
nothing :: Maybe Int
nothing = Nothing

{-# SCC text #-}
text :: String
text = "text"

{-# SCC number #-}
number :: Int
number = 5

{-# SCC fun #-}
fun :: Int -> Int
fun x = x + 1

{-# SCC lam #-}
lam :: Int -> Int
lam = \ x -> x + 1

inner :: R -> Int -> ([Int], Int)
inner r n = (picked, sum' made + n)
  where
    {-# SCC picked #-}
    picked = case r of R { two = t } -> t
    {-# SCC made #-}
    made = R n [n] r
    {-# SCC called #-}
    called = shift n
    {-# SCC shift #-}
    shift k = k + n
    sum' x = called + one x
