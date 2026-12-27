module ParseSpacedAsHidden where

firsts :: [Int] -> [Int]
firsts (xs @ (x : _)) = x : xs

both :: [Int] -> Int
both (ys @ (y : _)) = y + )
