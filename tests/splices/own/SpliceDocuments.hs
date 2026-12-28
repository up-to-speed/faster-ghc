{-# LANGUAGE TemplateHaskell, TypeFamilies #-}
-- | The module's own words,
-- in two lines.
module SpliceDocuments where

import Data.Char (toUpper)
import Language.Haskell.TH
import Language.Haskell.TH.Syntax

-- | A shape,
--   drawn on paper
data Shape
  = -- | It is round.
    Circle Int
  | Square
      { side :: Int -- ^ How long
      , colour :: String
      }

-- | First comment.
area
  :: Shape -- ^ of this
  -> Int   -- ^ in squares
area (Circle r) = 3 * r * r
area (Square s _) = s * s
-- ^ Second comment.

plain :: Int -> Int -> Int
plain = const

class Named a where
  -- | A name, as in 'show'
  name :: a -> String
  name _ = "nobody"

-- | How a shape is called
instance Named Shape where name _ = "shape"

type family Side a
-- | An equation
type instance Side Shape = Int

{- | A nested one
with 'area' -}
nested :: ()
nested = ()

-- |
silent :: ()
silent = ()

$(pure [])

-- What the comments say here and elsewhere
said :: [(String, Maybe String)]
said = $(do
  let ask what place = do { d <- getDoc place; pure (what, d) }
  rows <- sequence
    [ ask "module" ModuleDoc
    , ask "type" (DeclDoc ''Shape), ask "constructor" (DeclDoc 'Circle), ask "field" (DeclDoc 'side), ask "field without" (DeclDoc 'colour)
    , ask "function" (DeclDoc 'area), ask "argument" (ArgDoc 'area 0), ask "result" (ArgDoc 'area 1), ask "no argument" (ArgDoc 'area 7), ask "without" (DeclDoc 'plain)
    , ask "method" (DeclDoc 'name), ask "instance" (InstDoc (AppT (ConT ''Named) (ConT ''Shape))), ask "equation" (InstDoc (AppT (ConT ''Side) (ConT ''Shape)))
    , ask "nested" (DeclDoc 'nested), ask "silent" (DeclDoc 'silent)
    , ask "elsewhere" (DeclDoc 'map), ask "type elsewhere" (DeclDoc ''Maybe), ask "constructor elsewhere" (DeclDoc 'Just), ask "argument elsewhere" (ArgDoc 'toUpper 0)
    ]
  lift rows)

-- The last word counts, also if it was said before.
$(do
  before <- getDoc (DeclDoc 'plain)
  putDoc (DeclDoc 'plain) "Gives back the first number."
  first <- getDoc (DeclDoc 'plain)
  putDoc (DeclDoc 'plain) "Forgets the second number, unlike 'area' or `Data.Char.toUpper`."
  second <- getDoc (DeclDoc 'plain)
  putDoc (DeclDoc 'plain) "Gives back the first number."
  putDoc (ArgDoc 'plain 1) "It doesn't matter."
  putDoc (ArgDoc 'area 0) "Another 'Shape'"
  putDoc (DeclDoc 'silent) ""
  putDoc (DeclDoc 'nested) "\0 na\239ve \128512 'area'\n\n * a list\n"
  third <- mapM getDoc [DeclDoc 'plain, ArgDoc 'plain 1, ArgDoc 'area 0, DeclDoc 'silent, DeclDoc 'nested]
  sigD (mkName "told") [t|[Maybe String]|] >>= \s -> (\d -> [s, d]) <$> funD (mkName "told") [clause [] (normalB (lift (before : first : second : third))) []])

$(do
  made <- newName "made"
  addModFinalizer $ do
    putDoc (DeclDoc made) "Made by a splice, with 'made' and 'later'"
    putDoc ModuleDoc "Other words for the module"
    putDoc (InstDoc (AppT (ConT ''Named) (ConT ''Shape))) "Not what it said before"
  (: []) <$> valD (varP made) (normalB [|area (Circle 1)|]) [])

later :: Int
later = plain 1 2
