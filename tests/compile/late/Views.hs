{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
-- | Complete sets of pattern synonyms that name no result type, so the pattern checker tries them for every type.
module Views (View, pattern Nil, pattern (:>), pattern Both) where

newtype View a = View [a]

pattern Nil :: View a
pattern Nil <- View [] where Nil = View []

pattern (:>) :: a -> View a -> View a
pattern x :> xs <- View (uncons' -> Just (x, View -> xs)) where x :> View xs = View (x : xs)
{-# COMPLETE Nil, (:>) #-}

pattern Both :: Maybe a -> Either Int b -> (Maybe a, Either Int b)
pattern Both x y = (x, y)
{-# COMPLETE Both #-}

uncons' :: [a] -> Maybe (a, [a])
uncons' (x : xs) = Just (x, xs)
uncons' [] = Nothing
