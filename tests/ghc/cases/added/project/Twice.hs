{-# LANGUAGE TemplateHaskell #-}
module Twice where

import Quotes

twice :: Integer
twice = $(counted 5) + $(counted 5)
