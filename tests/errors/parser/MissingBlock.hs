{-# LANGUAGE NoRelaxedLayout #-}

module MissingBlock where

f x = case x of
         False -> do
    { return x; }
