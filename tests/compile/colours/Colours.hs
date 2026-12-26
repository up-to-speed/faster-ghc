-- The colours of messages: a place of several lines, one with tabs, one after letters outside of ASCII, one without columns
module Colours where

import Data.List

tabs	x = case x of { True ->
  1 }

größe = let ä = 'ä' in "ö" ++ ['ü' | _ <- [()], let unused = 1] ++ [ä]

{-# LANGUAGE Strict #-}
