{-# LANGUAGE MultiWayIf #-}
-- GHC's lexer passes over the newline after an `if`. So what follows may stand further left than the block around it, or at its column, and ends nothing.
module IfAtEnd where

left :: Int -> Int
left x = g x
  where g y = (if y > 0 then h (\b -> if
 b then 'a' else 'b') else 0)
        h k = length [k True]

same :: Int -> IO ()
same n = do
  print n
  if
  n > 3 then print 'a' else print 'b'
  if -- a comment
     {- and another
     one -}

  n > 4
    then print 'c'
    else print 'd'
  let k = if
 n > 5 then 'e' else 'f'
      l = 'g'
  print (k, l)

top :: Bool -> Char
top b = if
 b
  then 'h' else 'i'

bars :: Int -> Int
bars x = k + l
  where
    k = if
     | x > 3 -> 1
     | otherwise -> 2
    l = if
      { | x > 4 -> 3 | otherwise -> 4 }

of' :: Maybe Bool -> Char
of' m = case m of
    Just b | if
    b then True else False -> 'j'
    _ -> 'k'
