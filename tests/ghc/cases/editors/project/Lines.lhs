Literate Haskell: the places count from here.

> module Lines (greeting) where
> import Data.List
>   (intercalate)

The text between the code belongs to the file, too.

> greeting :: String
> greeting = intercalate ", " words' where
>   words' = ["hello", "w\246rld \t\"quoted\""]
