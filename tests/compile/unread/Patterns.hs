{-# LANGUAGE PatternSynonyms #-}
module Patterns where
import Synonyms
data D = D Int S T | E
pattern P :: Int -> S -> D
pattern P { pone, ptwo } <- D pone ptwo _
pattern Q :: Int -> S -> T -> D
pattern Q { qone, qtwo, qthree } = D qone qtwo qthree
dd :: D
dd = E
act :: Int -> Maybe D
act _ = Nothing
size :: [Int] -> Int
size = length
