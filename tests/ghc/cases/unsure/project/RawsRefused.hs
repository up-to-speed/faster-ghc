{-# LANGUAGE CPP #-}
module RawsRefused where

data R = R String

-- Because of the ' in this line, don't
refused = [R"one", R "two"]
