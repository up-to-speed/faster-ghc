module MissingLiftIO where

import Control.Monad.State
import Control.Monad.Except

type Eval a = StateT [(String, Int)] (Either String) a

look :: String -> Eval Int
look x = do
  env <- get
  case lookup x env of
    Nothing -> Left ("unbound " ++ x)
    Just v -> v

assign :: String -> Int -> Eval ()
assign x v = do
  env <- get
  print env
  put (x, v) : env

divide :: Int -> Int -> Eval Int
divide _ 0 = throwError 0
divide a b = return a / b

runEval :: Eval a -> Either String a
runEval m = runStateT m []

test :: IO ()
test = do
  r <- runEval (assign "x" 1 >> look "x")
  putStrLn r
