{-# LANGUAGE TemplateHaskell, RankNTypes #-}
-- An instance takes over the INLINE pragma of a class's default method, but not across a splice.
module InlineDefaults where

type Lens s a = forall f. Functor f => (a -> f a) -> s -> f s

data Options = Options { width :: Int, title :: String }
data Request = Request { options :: Options, day :: Int }

class HasOptions s where
  theOptions :: Lens s Options
  theWidth :: Lens s Int
  theWidth = theOptions . theWidth
  {-# INLINE theWidth #-}
  theTitle :: Lens s String
  theTitle = theOptions . theTitle
  {-# INLINE [1] theTitle #-}
  plain :: s -> Int
  plain _ = 0

instance HasOptions Options where
  theOptions = id
  theWidth f (Options x y) = fmap (\z -> Options z y) (f x)
  theTitle f (Options x y) = fmap (\z -> Options x z) (f y)

newtype Same = Same Options
instance HasOptions Same where theOptions f (Same x) = fmap Same (f x)

$(pure [])

instance HasOptions Request where theOptions f (Request x y) = fmap (\z -> Request z y) (f x)

$(pure [])

newtype Other = Other Request
instance HasOptions Other where theOptions f (Other x) = fmap Other (theOptions f x)
