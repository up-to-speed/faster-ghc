module ParseNoDo where

greet :: IO ()
greet =
  name <- getLine
  putStrLn name
