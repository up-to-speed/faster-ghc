{-# LANGUAGE OverloadedStrings #-}
-- | Writes one stage boundary of one module as text, in the format of docs/exact.md: words separated by blanks, with
-- the tables of strings, modules and names (`fhc.exact.Names`) at the front. `fhc.exact.DumpReader` reads it.
module Out
  ( Out, newOut, newSpanned, finish, capture, put
  , con, new, int, integer, word, unique, bool, list, line
  , bytes, faststr, moduleId, module_, name, space, place
  , Table, newTable, entry, same, Front (..), front
  , uniqueCounter
  ) where

import qualified Data.ByteString as B
import qualified Data.ByteString.Builder as BB
import qualified Data.ByteString.Lazy as BL
import Data.IORef
import qualified Data.Map.Strict as M
import Data.Word (Word64)
import Foreign.Ptr (Ptr)
import Foreign.Storable (peek)
import System.IO

import GHC.Data.FastString
import GHC.Types.Name
import GHC.Types.SrcLoc
import GHC.Types.Unique
import GHC.Unit.Module (Module, moduleName, moduleNameFS, moduleUnit)
import GHC.Unit.Types (unitFS)

foreign import ccall "&ghc_unique_counter64" ghc_unique_counter64 :: Ptr Word64

-- | How many uniques GHC has given out.
uniqueCounter :: IO Word64
uniqueCounter = peek ghc_unique_counter64

-- | What is written so far, and the tables it refers to.
data Out = Out
  { body :: !(IORef BB.Builder)
  , strings :: !(Table B.ByteString)
  , modules :: !(Table Module)
  -- | By unique and text: a tidied variable keeps its unique.
  , names :: !(Table (Word64, B.ByteString))
  -- | Places in the source, for the stages of the front end: there each name comes with the place where it is bound.
  , places :: !(Maybe (Table [Int]))
  }

-- | Things numbered from 1 in the order in which they were first mentioned, each with its text.
data Table k = Table !(IORef (M.Map k Int)) !(IORef BB.Builder)

newTable :: IO (Table k)
newTable = Table <$> newIORef M.empty <*> newIORef mempty

newOut :: IO Out
newOut = Out <$> newIORef mempty <*> newTable <*> newTable <*> newTable <*> pure Nothing

newSpanned :: IO Out
newSpanned = newTable >>= \t -> (\o -> o { places = Just t }) <$> newOut

-- | The number of a key. The action writes a new one's text to an 'Out' that shares the tables.
entry :: Ord k => Out -> Table k -> k -> (Out -> IO ()) -> IO Int
entry o (Table ids text) k write = do
  seen <- readIORef ids
  case M.lookup k seen of
    Just i -> return i
    Nothing -> do
      own <- newIORef mempty
      write o { body = own }
      -- Writing the text may itself have added entries.
      i <- (+ 1) . M.size <$> readIORef ids
      modifyIORef' ids (M.insert k i)
      t <- readIORef own
      modifyIORef' text (<> t <> "\n")
      return i

-- | What an action writes, instead of writing it. It shares the tables.
capture :: Out -> (Out -> IO ()) -> IO BB.Builder
capture o write = do
  own <- newIORef mempty
  write o { body = own }
  readIORef own

-- | The number of an entry that has no other key than its text.
same :: Out -> Table B.ByteString -> (Out -> IO ()) -> IO Int
same o table write = do
  text <- BL.toStrict . BB.toLazyByteString <$> capture o write
  entry o table text (\t -> put t (BB.byteString text))

-- | A table as it is written: its title, how many entries it has, and their text.
data Front = Front !String !Int !BB.Builder

front :: String -> Table k -> IO Front
front title (Table ids text) = Front title . M.size <$> readIORef ids <*> readIORef text

-- | Writes the file: the stage, the tables (the given ones last), then the body.
finish :: Out -> FilePath -> String -> [Front] -> IO ()
finish o path stage more = withBinaryFile path WriteMode $ \h -> do
  hSetBuffering h (BlockBuffering (Just 1048576))
  BB.hPutBuilder h ("stage " <> BB.string7 stage <> "\n")
  common <- sequence ([front "strings" (strings o), front "modules" (modules o), front "names" (names o)] ++ maybe [] (pure . front "spans") (places o))
  mapM_ (\(Front title n text) -> BB.hPutBuilder h (BB.string7 title <> " " <> BB.intDec n <> "\n" <> text)) (common ++ more)
  readIORef (body o) >>= BB.hPutBuilder h
  BB.hPutBuilder h "\nend\n"

-- | Evaluates what it writes, as do those below: some values only read an interface when somebody looks at them, and that takes unique numbers.
put :: Out -> BB.Builder -> IO ()
put o !b = modifyIORef' (body o) (<> b)

-- | A variant's name.
con :: Out -> BB.Builder -> IO ()
con o !b = put o (b <> " ")

-- | A variant's name on a new line.
new :: Out -> BB.Builder -> IO ()
new o b = put o ("\n" <> b <> " ")

line :: Out -> IO ()
line o = put o "\n"

int :: Out -> Int -> IO ()
int o !n = con o (BB.intDec n)

integer :: Out -> Integer -> IO ()
integer o !n = con o (BB.integerDec n)

word :: Out -> Word64 -> IO ()
word o !n = con o (BB.word64Dec n)

unique :: Out -> Unique -> IO ()
unique o = word o . getKey

bool :: Out -> Bool -> IO ()
bool o b = con o (if b then "1" else "0")

list :: Out -> (a -> IO ()) -> [a] -> IO ()
list o f xs = int o (length xs) >> mapM_ f xs

quoted :: B.ByteString -> BB.Builder
quoted s = "\"" <> go s <> "\""
  where
    go b = case B.span plain b of
      (p, r) -> BB.byteString p <> maybe mempty (\(c, r') -> "\\" <> BB.word8HexFixed c <> go r') (B.uncons r)
    plain c = c >= 32 && c < 127 && c /= 34 && c /= 92

-- | A string, by its number.
bytes :: Out -> B.ByteString -> IO ()
bytes o s = entry o (strings o) s (\t -> put t (quoted s)) >>= int o

faststr :: Out -> FastString -> IO ()
faststr o = bytes o . bytesFS

moduleId :: Out -> Module -> IO Int
moduleId o m = entry o (modules o) m $ \t -> do
  faststr t (unitFS (moduleUnit m))
  faststr t (moduleNameFS (moduleName m))

module_ :: Out -> Module -> IO ()
module_ o m = moduleId o m >>= int o

-- | A place, by its number: file, line, column, end line, end column. `noSrcSpan` is 0. A place outside any file has file 0,
-- and its line says what it is: 1 wired in, 2 interactive, 3 generated, 4 other.
place :: Out -> SrcSpan -> IO ()
place o x = case (x, places o) of
  (_, Nothing) -> return ()
  (UnhelpfulSpan UnhelpfulNoLocationInfo, _) -> int o 0
  (RealSrcSpan s _, Just t) ->
    let ends = [srcSpanStartLine s, srcSpanStartCol s, srcSpanEndLine s, srcSpanEndCol s]
    in entry o t (uniqueOfFS (srcSpanFile s) : ends) (\r -> faststr r (srcSpanFile s) >> mapM_ (int r) ends) >>= int o
  (UnhelpfulSpan why, Just t) ->
    let k = case why of UnhelpfulWiredIn -> 1; UnhelpfulInteractive -> 2; UnhelpfulGenerated -> 3; _ -> 4
    in entry o t [k] (\r -> mapM_ (int r) [0, k, 0, 0, 0]) >>= int o

-- | Which namespace a name is in.
space :: OccName -> BB.Builder
space occ
  | isDataOcc occ = "Data"
  | isTvOcc occ = "TyVar"
  | isTcOcc occ = "TcCls"
  | isFieldOcc occ = "Field"
  | otherwise = "Var"

-- | A name, by its number. The text of a record field is `$fld:Con:field`, which is what symbols have.
name :: Out -> Name -> IO ()
name o n = i >>= int o
  where
    occ = nameOccName n
    i = entry o (names o) (getKey (nameUnique n), bytesFS (occNameMangledFS occ)) $ \t -> do
      unique t (nameUnique n)
      maybe (int t 0) (module_ t) (nameModule_maybe n)
      faststr t (occNameMangledFS occ)
      con t (space occ)
      con t sort
      place t (nameSrcSpan n)
    sort | isWiredInName n = "WiredIn"
         | isExternalName n = "External"
         | isSystemName n = "System"
         | otherwise = "Internal"
