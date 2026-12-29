{-# LANGUAGE FlexibleContexts #-}
module StateStack where

import Control.Monad.Reader
import Control.Monad.State
import qualified Data.Map as Map

data Config = Config { limit :: Int, label :: String }
data Counter = Counter { hits :: Int, seen :: Map.Map String Int }

type App = ReaderT Config (StateT Counter IO)

-- the state's type is not the stack's
bump :: App ()
bump = modify (+ 1)

-- a missing lift
greet :: App ()
greet = do
  name <- asks label
  putStrLn ("hello " ++ name)

-- a missing constraint
tick :: Monad m => m Int
tick = do
  n <- get
  put (n + 1)
  return n

-- a pure value where an action is expected
current :: App Int
current = do
  c <- get
  hits c

-- arguments in the wrong order
run :: App a -> IO (a, Counter)
run app = runStateT (Counter 0 Map.empty) (runReaderT app (Config 3 "x"))

-- the last statement is a binding's result thrown away
total :: App Int
total = do
  n <- gets hits
  m <- asks limit
  when (n > m) $ return n
  liftIO (print n)

-- `when` with a condition in the monad
check :: App ()
check = when (gets ((> 3) . hits)) $ liftIO (putStrLn "many")
