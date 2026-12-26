{-# LANGUAGE ImplicitParams #-}
module Implicit where

logged :: (?level :: Int) => String -> String
logged s = s ++ show ?level

silent :: String
silent = logged "x"

other :: (?name :: String) => String
other = logged ?name ++ ?missing
