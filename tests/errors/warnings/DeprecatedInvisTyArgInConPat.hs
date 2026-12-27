module DeprecatedInvisTyArgInConPat where

f :: Maybe a -> Maybe a
f (Just @b x) = Just @b x
f Nothing = Nothing
