-- | GHC knows the names of all packages before it reads a module. A field of such a name comes elsewhere in the list of what its type exports.
module Packages where

-- | Where a parser is
data Position = Position
  { line :: Int -- ^ from 1
  , filepath :: FilePath
  , text :: String -- ^ all of it
  , column :: Int
  , pretty :: Bool
  }

-- | A name that stands in the module before the type does
type Other = Several

data Several = One { base, first, containers :: Int } | Two { second, first :: Int, deepseq :: Position }

{- | After one of the fields -}
data Late = Late { line' :: Int, process :: Int, unix :: Int, array, stm :: Bool }
