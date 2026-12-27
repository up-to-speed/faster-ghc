{-# LANGUAGE QuasiQuotes, TemplateHaskell #-}
-- | Its splices need modules of the same package.
module Uses where

import Tools

data Shape = Circle | Square Int | Point deriving Show

[names|one three|]

-- What comes before this can be asked for.
pure []

cube :: Int -> Int
cube = $(power 3)

shapes :: [String]
shapes = $(constructors ''Shape)

said :: [String]
said = [names|two words|]

isLong :: String -> Bool
isLong [names|long|] = True
isLong _ = False

size :: [names|Int|]
size = $$(twice 21)

note, welcome :: String
note = $(contents "notes.txt")
welcome = $hello
