{-# LANGUAGE RankNTypes #-}
module RankN where

type Lens s t a b = forall f. Functor f => (a -> f b) -> s -> f t

applyBoth :: (forall a. a -> a) -> (Int, Bool) -> (Int, Bool)
applyBoth f (a, b) = (f a, f b)

bad1 = applyBoth (+ 1) (1, True)
bad2 = applyBoth not (1, True)

inferred f = (f 'a', f True)

lensFst :: Lens (a, c) (b, c) a b
lensFst f (a, c) = fmap (\b -> (c, b)) (f a)

lenses :: [Lens (a, a) (a, a) a a]
lenses = [lensFst]

withShow :: (forall a. Show a => a -> r) -> r
withShow k = k 3

used :: String
used = withShow id

church :: (forall r. (a -> r -> r) -> r -> r) -> [a]
church k = k (:)

composed :: (forall a. [a] -> Int) -> Int
composed = length . ($ "abc")
