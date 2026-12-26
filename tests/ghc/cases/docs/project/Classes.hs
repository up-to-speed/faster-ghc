{-# LANGUAGE DefaultSignatures, TypeFamilies, StandaloneDeriving, FlexibleInstances, FlexibleContexts, MultiParamTypeClasses, FunctionalDependencies, InstanceSigs #-}
-- | Classes and what belongs to them
module Classes where

-- | A container
class Container f where
  {-# MINIMAL empty, insert #-}
  -- | after a pragma
  -- | What it holds
  type Elem f
  type Elem f = Int
  -- ^ after the default

  -- | How it's kept
  data Kept f :: *

  infixr 5 `insert`
  -- | Nothing in it
  empty :: f
  -- | One more
  insert :: Elem f -- ^ this one
         -> f -> f

  -- | All of them
  toL :: f -> [Elem f]
  default toL :: (f ~ [Elem f]) => f -- ^ a list
              -> [Elem f] -- ^ itself
  -- ^ of lists
  toL = id
  -- ^ this belongs to the definition

  {-# INLINE size #-}
  -- | after another pragma
  size, count :: f -> Int -- ^ how many
  size = const 0
  count = size

-- | Lists are containers.
instance Container [a] where
  -- | the elements
  type Elem [a] = a
  -- | kept as they are
  data Kept [a] = Nil -- ^ none
    | Cons a -- ^ the first
        [a] -- ^ the others
    deriving (Show -- ^ to look at
             )
  -- | not heard
  empty = []
  insert :: a -> [a] -> [a] -- ^ not heard
  insert = (:)

-- | Two parameters
class Conv a b | a -> b where conv :: a -> b -- ^ on one line

-- | without a body
class Conv a a => Same a -- ^ behind it

data T = A | B -- ^ the second
-- | On its own
deriving instance Eq T
deriving instance Show T -- ^ behind it

-- | An open family
type family Open a
-- | An instance of it
type instance Open Int = Bool -- ^ and behind it
type instance Open Bool = Int

-- | A closed one
type family Closed a where
  -- | not heard
  Closed Int = Bool
  Closed a = a -- ^ behind the last
