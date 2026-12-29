-- | The pattern checker compares `first` with `second`. In what a `case` looks at, GHC doesn't ask which arguments are dictionaries, so the superclasses of `Key` stay unread.
module Where where

import Key

names :: Bool -> [Int]
names b = first : second : map (+ first) [second]
  where
    first = case find "first" b of
        Just n -> n
        _ -> 1
    second = case find "second" b of
        Just n -> n
        _ -> 2
