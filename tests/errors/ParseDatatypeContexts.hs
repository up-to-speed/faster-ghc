module ParseDatatypeContexts where

data Eq a => Set a = Nil | Cons a (Set a)

newtype (Eq a, Show a) => Box a = Box a

firsts :: [a] -> [a]
firsts (xs @ (_ : _)) = xs
firsts [] = []
