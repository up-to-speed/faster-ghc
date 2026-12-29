module MissingInstanceMonads where

import Control.Monad.State
import Control.Monad.Writer
import Data.Functor.Identity

newtype App a = App { runApp :: StateT Int (WriterT [String] IO) a }

step :: App ()
step = do
  n <- get
  tell ["n is " ++ show n]
  put (n + 1)

logged :: Writer String Int
logged = do
  tell 'x'
  tell ["y"]
  return 3

inner :: State Int String
inner = do
  modify show
  gets id

evaluated :: Int
evaluated = evalState inner 0

ran :: (Int, String)
ran = runWriter (runStateT inner 3)
