module Main where

import Basket
import Egg
import Fox
import Hen

main :: IO ()
main = do
    let hens = [Hen 3 [Egg 50 Nothing, Hatched], Chick, Hen 4 [Egg 60 (Just (Hen 2 []))]]
        eggs = [ e | Hen _ es <- hens, e <- es ]
    print (chooses hens, total eggs, map load hens, map mother eggs)
