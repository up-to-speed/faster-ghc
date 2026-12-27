module Late where
import {-# SOURCE #-} Early
data Late = Late [Early]
count :: Late -> Int
count (Late es) = sum (map late es)
