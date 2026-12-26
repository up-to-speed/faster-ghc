{-# LANGUAGE RankNTypes, PatternSynonyms, CApiFFI, TypeOperators, LinearTypes, UnicodeSyntax #-}
module Arguments where

import Foreign.C.Types

-- | Everything has a comment.
f :: forall a b. (Show a, Eq b) -- not for Haddock
  => (a -> b) -- ^ a function
  -> (forall c. c -> c) -- ^ another
  -> {-| before -} Int -> Maybe a -- ^ twice
  -> IO () -- ^ and the result
f _ _ _ _ = pure ()

g ::
     Int -- ^ one
     -- ^ two for one
  -> forall a. Show a => a -- ^ in the middle
  -> Int ⊸ Bool -- ^ linear
g _ _ = undefined

-- | The square root
foreign import ccall unsafe "math.h sqrt" c_sqrt
  :: CDouble -- ^ of this
  -> CDouble

-- | A synonym
type Handler a = a -- ^ what happened
  -> Int -- ^ when
  -> IO ()

-- | A pattern
pattern Two :: a -- ^ first
            -> a -- ^ second
            -> [a]
pattern Two x y = [x, y]

type a + b = Either a b
h :: Int + Bool + Char -- ^ operators
  -> () -- ^ nothing
h _ = ()

-- | -- ^ mixed ones
i, j -- ^ not here
  :: Int -- ^ for both
i = 1
j = 2

-- |
k :: Int -- ^
k = 3

-- |    spaces around   
--	a tab before 'k'	'j'
--
--
l :: Int
l = 4 {-^ behind -} {-^ and again -}

{-|-}
m :: Int
m = 5

{-| {- inside -} 'f' `g` '`h`' '(i)' `(+)` '(Prelude.+)' 'Foreign.C.Types.CInt' 'don't' ''
	'Handler' -}
n :: Int
n = 6
