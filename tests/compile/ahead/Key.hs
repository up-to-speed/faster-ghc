module Key where

import Kind
import Sort

class Kind a => Key a where find :: String -> a -> Maybe Int

instance Sort Bool where sort = fromEnum

instance Kind Bool where
    kind = fromEnum
    kinds = replicate 2 . fromEnum

instance Key Bool where find name b = if b then Just (length name) else Nothing
