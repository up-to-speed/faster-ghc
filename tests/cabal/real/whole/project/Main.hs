module Main where

import Network.HostName (getHostName)

main :: IO ()
main = getHostName >>= putStrLn
