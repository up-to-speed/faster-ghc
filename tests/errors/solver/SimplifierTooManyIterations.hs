-- flags: -fconstraint-solver-iterations=1
{-# LANGUAGE FunctionalDependencies #-}

module SimplifierTooManyIterations where

class C a b | a -> b where
  c :: a -> b

instance C Int Bool where
  c = even

run :: (forall s. s -> b) -> b
run f = f ()

y = run (\_ -> c (1 :: Int))
