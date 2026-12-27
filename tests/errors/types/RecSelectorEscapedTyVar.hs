module RecSelectorEscapedTyVar where

data T = forall a. Show a => MkT { value :: a }

f :: T -> String
f t = show (value t)
