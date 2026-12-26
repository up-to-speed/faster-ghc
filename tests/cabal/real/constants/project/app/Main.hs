module Main where
import C.One
import C.Two
import C.Deep.Three
import C.Plain
import C.Functions
import C.UsesFunctions
import Five
import Seven
import Own

main :: IO ()
main = do
  print [pairSize, bigAt, pairAlignment, fromCpp, fromCc, version, three, plain, madeSize, offsetOfB, five, seven, own, e2big, eacces]
  putStrLn name
  print (doubled 21)
