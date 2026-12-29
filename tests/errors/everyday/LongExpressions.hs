module LongExpressions where

report :: Int -> [String] -> String
report count names =
  "There are " ++ show count ++ " names and the longest of them has " ++ maximum (map length names) ++ " letters, which is " ++ (if count > 3 then "many" else "few")

steps :: Int -> Either String Int
steps n = do
  a <- if n > 3 then Right (n * 2) else Left "too small to be doubled by this function"
  b <- case a of { 8 -> Right 1; 10 -> Right 2; 12 -> Left 3; _ -> Left "nothing known about this one" }
  let c = a + b; d = c * 2; e = d - 1
  if e > 100 then Left ("too large: " ++ e) else Right (a + b + c + d + e)

table = [ (x, y, z) | x <- [1 .. 10], let z = x * 2, y <- "abc", z == y, odd x, even (length (show x) + length [y]) ]
