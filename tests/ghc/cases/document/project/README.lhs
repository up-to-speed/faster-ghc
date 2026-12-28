# A document

> This is a quotation. GHC's own program would take it for code.

```haskell
{-# OPTIONS_GHC -Wall #-}
module Main (main) where
import Words (word)
```

The program says a word:

```haskell
main :: IO ()
main = putStrLn (word ++ unused)
  where unused = ""; other = 'x'
```

```sh
runghc README.lhs
```
