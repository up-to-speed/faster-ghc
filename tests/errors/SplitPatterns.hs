module SplitPatterns where

data T = Value Int | Values [Int] | Valued { value :: Int }

f :: T -> Int
f (Vale n) = n
f (Values ns) = sum values
f Valued { valu = n } = n
f (Value value) = Value' + valve
  where value' = value
