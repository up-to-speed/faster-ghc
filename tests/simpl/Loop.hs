-- Self-application without recursion: inlining goes on for ever, and GHC gives up with "Simplifier ticks exhausted". So must we.
module Loop where

newtype Rec a = Rec (Rec a -> a)
data Rec2 a = Rec2 (Rec2 a -> a)

self :: Rec a -> a
self (Rec f) = f (Rec f)

omega :: a
omega = (\x -> case x of Rec f -> f x) (Rec (\x -> case x of Rec f -> f x))

omega2 :: a
omega2 = (\x -> case x of Rec2 f -> f x) (Rec2 (\x -> case x of Rec2 f -> f x))

fix' :: (a -> a) -> a
fix' f = (\x -> case x of Rec g -> f (g x)) (Rec (\x -> case x of Rec g -> f (g x)))
