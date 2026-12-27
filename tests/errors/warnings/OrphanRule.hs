-- flags: -Worphans
module OrphanRule where

{-# RULES "reverse/reverse" forall xs. reverse (reverse xs) = xs #-}
