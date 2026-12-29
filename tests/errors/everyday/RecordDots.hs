{-# LANGUAGE OverloadedRecordDot, DuplicateRecordFields, NoFieldSelectors, NamedFieldPuns, RecordWildCards #-}
module RecordDots where

data Person = Person { name :: String, age :: Int, home :: Address }
data Address = Address { street :: String, town :: String }
data Company = Company { name :: String, owner :: Person }

a :: Person -> String
a p = p.nam

b :: Company -> Int
b c = c.owner.age.years

c :: Person -> Int
c p = p.name

d :: Person -> String
d p = name p

e x = x.name

f :: Person -> String
f Person { name, town } = name

g :: Person -> Person
g Person {..} = Person { name = age, .. }

h :: [Person] -> [String]
h = map (.town)

i :: Person
i = Person { .. }
