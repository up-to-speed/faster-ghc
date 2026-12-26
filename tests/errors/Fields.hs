{-# LANGUAGE OverloadedRecordDot #-}
module Fields where

data Person = Person { name :: String, age :: Int }

data Company = Company { title :: String, owner :: Person }

display :: Company -> String
display c = c.title ++ c.owner.name ++ c.owner.nam

years :: Company -> Int
years c = c.age

wrong :: Person -> Bool
wrong p = p.age
