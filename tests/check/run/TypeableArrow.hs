module Main where

import Data.Typeable

newtype Q g a = Q (g a)
newtype Same a = Same a

main :: IO ()
main = do
  print (typeRep (Proxy :: Proxy (->)))
  print (typeRep (Proxy :: Proxy ((->) Int)))
  print (typeRep (Proxy :: Proxy (Q ((->) Bool) Char)))
  print (typeRep (Proxy :: Proxy (Int -> Bool)) == funResultTy' (typeRep (Proxy :: Proxy (() -> Int -> Bool))))
  case gcast2 (Same (+ 1)) :: Maybe (Same (Int -> Int)) of
    Just (Same f) -> print (f 1)
    Nothing -> putStrLn "different"
  where funResultTy' t = maybe t id (funResultTy t (typeRep (Proxy :: Proxy ())))
