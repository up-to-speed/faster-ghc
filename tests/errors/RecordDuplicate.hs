{-# LANGUAGE DuplicateRecordFields #-}
module RecordDuplicate where

data Person = Person { name :: String, age :: Int, other :: Int }

data Animal = Animal { name :: String, owner :: Person }

older :: Animal -> Animal
older a = a { name = "x" }

shown :: Person -> String
shown p = name p

mixed :: Animal -> Animal
mixed a = a { age = 1, owner = undefined }

three :: Animal -> Animal
three a = a { age = 1, other = 2, owner = undefined }
