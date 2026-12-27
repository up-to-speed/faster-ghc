module ParseTypeArgument2 where

f :: IO Int
f = do
  long @Int x <- return 1
  return x
