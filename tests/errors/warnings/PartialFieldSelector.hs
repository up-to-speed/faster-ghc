-- flags: -Wpartial-fields
module PartialFieldSelector where

data Shape
  = Circle { radius :: Double }
  | Square { side :: Double }
  | Empty
