-- flags: -Wall
module OrphanInstance where

instance Show (a -> b) where
  show _ = "function"
