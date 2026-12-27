-- flags: -Wwrong-do-bind
module WrongDoBind where

f :: Maybe Int
f = do
  return (Just 1)
  return 2
