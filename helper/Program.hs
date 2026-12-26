{-# LANGUAGE CPP #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE MagicHash #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE UnboxedTuples #-}
{-# OPTIONS_GHC -O1 #-}
-- | Has fhc generate a module's code, which takes a tenth of the time that GHC needs. GHC goes as far as the final STG program and writes
-- it to a file. `fhc.exact.stg.Dump` (@src/exact/stg/read.blood@) reads it, and `fhc.exact.backend` makes the same object file from it
-- as GHC would.
--
-- This has to be fast: it writes bytes into memory and finds what it has seen before by its address. @tools/oracle/stages@ uses it for the
-- tests of the code generator, so @tests\/stgcmm\/run.sh --ghc PACKAGE@ compares the object files that come of it with GHC's.
module Program
#if __GLASGOW_HASKELL__ == 908
  (Files, newFiles, isPlain, compileTo, writeProgram) where

import Control.Monad
import qualified Data.ByteString as B
import qualified Data.ByteString.Unsafe as B
import Data.Foldable (fold)
import Data.IORef
import qualified Data.IntMap.Strict as I
import qualified Data.List.NonEmpty as NE
import Data.Word
import Foreign.Marshal.Alloc (mallocBytes, reallocBytes)
import Foreign.Ptr
import Foreign.Storable
import GHC.Exts (Addr#, Ptr (..), isTrue#, reallyUnsafePtrEquality#)
import GHC.Float (castDoubleToWord64, castFloatToWord32)
import System.IO

import GHC.Builtin.PrimOps (PrimCall (..), primOpTag)
import GHC.Builtin.Types.Prim
import GHC.Cmm.MachOp (FMASign (..))
import GHC.Core (AltCon (..))
import GHC.Core.DataCon
import GHC.Core.TyCon
import GHC.Core.TyCo.Rep (Type (..), scaledThing)
import GHC.Core.Type (isUnboxedSumType, isUnboxedTupleType, tyConAppTyCon, tyConAppTyCon_maybe)
import GHC.CoreToStg (coreToStg)
import GHC.CoreToStg.Prep (corePrepPgm)
import GHC.Data.FastString
import GHC.Driver.Backend (backendGeneratesCode, ncgBackend)
import GHC.Driver.Config.CoreToStg (initCoreToStgOpts)
import GHC.Driver.Config.CoreToStg.Prep (initCorePrepConfig, initCorePrepPgmConfig)
import GHC.Driver.Config.Stg.Pipeline (initStgPipelineOpts)
import GHC.Driver.Config.StgToCmm (initStgToCmmConfig)
import GHC.Driver.Env.Types
import GHC.Driver.Ppr (showSDoc)
import GHC.Driver.Session
import GHC.Platform.Ways
import GHC.Runtime.Heap.Layout (ArgDescr (..))
import GHC.Stg.InferTags.TagSig (TagInfo (..), TagSig (..))
import GHC.Stg.Pipeline (stg2stg)
import GHC.Stg.Syntax
import GHC.StgToCmm.Config
import GHC.StgToCmm.Types
import GHC.Types.Basic (FunctionOrData (..), TopLevelFlag (..))
import GHC.Types.ForeignCall
import GHC.Types.ForeignStubs (CHeader (..), CStub (..), ForeignStubs (..))
import GHC.Types.Id
import GHC.Types.Id.Info (mayHaveCafRefs)
import GHC.Types.Literal
import GHC.Types.Name
import GHC.Types.RepType
import GHC.Types.Unique
import GHC.Types.Var.Set (dVarSetElems)
import GHC.Unit.Module (ModLocation, Module, moduleNameFS, moduleName, moduleUnit)
import GHC.Unit.Module.ModGuts (CgGuts (..))
import GHC.Unit.Types (toUnitId, unitFS, unitIdFS)
import GHC.Utils.Outputable (pprCode)

foreign import ccall "&ghc_unique_counter64" uniqueCounter :: Ptr Word64

-- | Whether fhc generates the code that GHC would. The first flags are those of a session without any options but what linking needs. fhc's
-- code generator is GHC's without optimization, so every flag that changes generated code must be as it is there. Modules with C code
-- of their own stay with GHC, which has the C compiler make a part of their object file.
isPlain :: DynFlags -> DynFlags -> CgGuts -> Bool
isPlain usual flags guts = noStubs && null (cg_foreign_files guts) && debugLevel flags == 0 && fullWays (ways flags) == fullWays (ways usual)
  && backendGeneratesCode (backend flags) && show (backend flags) == show ncgBackend
  && all (\f -> gopt f flags == gopt f usual) deciding
  && cmmProcAlignment flags == cmmProcAlignment usual && maxInlineMemcpyInsns flags == maxInlineMemcpyInsns usual
  && maxInlineMemsetInsns flags == maxInlineMemsetInsns usual
  where
    noStubs = case cg_foreign guts of
      NoStubs -> True
      ForeignStubs (CHeader header) (CStub code starts ends) -> null starts && null ends && all (null . showSDoc flags . pprCode) [header, code]
    deciding =
      [ Opt_AlignmentSanitisation, Opt_AsmShortcutting, Opt_CatchNonexhaustiveCases, Opt_CfgBlocklayout, Opt_CmmControlFlow, Opt_CmmElimCommonBlocks
      , Opt_CmmSink, Opt_CmmStaticPred, Opt_CmmThreadSanitizer, Opt_CoreConstantFolding, Opt_DoTagInferenceChecks, Opt_ExposeInternalSymbols
      , Opt_ExternalDynamicRefs, Opt_Hpc, Opt_InfoTableMap, Opt_PIC, Opt_ProfLateCcs, Opt_RegsGraph, Opt_RegsIterative, Opt_SplitSections, Opt_Ticky
      , Opt_Ticky_AP, Opt_WeightlessBlocklayout ]

-- | GHC's back end as far as the final STG program, which goes to a file. Gives how many unique numbers GHC has given out by then: the
-- code generator goes on from there.
compileTo :: Files -> FilePath -> HscEnv -> CgGuts -> ModLocation -> IO Word64
compileTo files path env guts location = do
  let flags = hsc_dflags env
      m = cg_module guts
      types = filter isDataTyCon (cg_tycons guts)
  prep <- initCorePrepConfig env
  prepared <- corePrepPgm (hsc_logger env) prep (initCorePrepPgmConfig flags []) m location (cg_binds guts) types
  let (initial, _, _) = coreToStg (initCoreToStgOpts flags) m location prepared
  (final, _) <- stg2stg (hsc_logger env) [] (initStgPipelineOpts flags False) m initial
  writeProgram files path "stg" m (initStgToCmmConfig flags m) types dVarSetElems (map fst final)
  peek uniqueCounter

-- Memory for bytes

-- | Bytes in memory that isn't the garbage collector's: where they start, where the next one goes and where the room ends.
newtype Bytes = Bytes (Ptr (Ptr Word8))

newBytes :: IO Bytes
newBytes = do
  let size = 65536
  from <- mallocBytes size
  t <- mallocBytes (3 * sizeOf from)
  poke t from >> pokeElemOff t 1 from >> pokeElemOff t 2 (from `plusPtr` size)
  pure (Bytes t)

-- | Where the next bytes go. There is room for so many.
room :: Bytes -> Int -> IO (Ptr Word8)
room (Bytes t) n = do
  at <- peekElemOff t 1
  end <- peekElemOff t 2
  if end `minusPtr` at >= n then pure at else do
    from <- peek t
    let used = at `minusPtr` from
        size = max (2 * (end `minusPtr` from)) (used + n)
    new' <- reallocBytes from size
    poke t new' >> pokeElemOff t 2 (new' `plusPtr` size)
    pure (new' `plusPtr` used)
{-# INLINE room #-}

wrote :: Bytes -> Ptr Word8 -> IO ()
wrote (Bytes t) = pokeElemOff t 1
{-# INLINE wrote #-}

-- | A word that is known in advance, and a blank.
con :: Bytes -> Addr# -> IO ()
con t w = room t 32 >>= go (Ptr w)
  where
    go from to = peek from >>= \case
      0 -> poke to blank >> wrote t (to `plusPtr` 1)
      c -> poke to (c :: Word8) >> go (from `plusPtr` 1) (to `plusPtr` 1)

blank :: Word8
blank = 32

int :: Bytes -> Int -> IO ()
int t n
  | n < 0 = room t 1 >>= \p -> poke p 45 >> wrote t (p `plusPtr` 1) >> word t (negate (fromIntegral n))
  | otherwise = word t (fromIntegral n)

word :: Bytes -> Word64 -> IO ()
word t n = do
  p <- room t 21
  if n < 10 then poke p (48 + fromIntegral n) >> poke (p `plusPtr` 1) blank >> wrote t (p `plusPtr` 2) else do
    let size = digits 1 n
        fill to x
          | x < 10 = poke to (48 + fromIntegral x)
          | otherwise = case x `quotRem` 10 of (q, r) -> poke to (48 + fromIntegral r :: Word8) >> fill (to `plusPtr` (-1)) q
    fill (p `plusPtr` (size - 1)) n
    poke (p `plusPtr` size) blank
    wrote t (p `plusPtr` (size + 1))
  where
    digits :: Int -> Word64 -> Int
    digits !k x = if x < 10 then k else digits (k + 1) (x `quot` 10)

bool :: Bytes -> Bool -> IO ()
bool t b = int t (if b then 1 else 0)

list :: Bytes -> (a -> IO ()) -> [a] -> IO ()
list t f xs = int t (length xs) >> mapM_ f xs
{-# INLINE list #-}

-- | Bytes in quotes. What isn't printable, and quotes and backslashes, are written in hex.
quoted :: Bytes -> B.ByteString -> IO ()
quoted t s = B.unsafeUseAsCStringLen s $ \(from, size) -> do
  let end = castPtr from `plusPtr` size
      go p to
        | p == end = pure to
        | otherwise = peek p >>= \c ->
            if c >= 32 && c < 127 && c /= 34 && c /= 92 then poke to c >> go (p `plusPtr` 1) (to `plusPtr` 1) else do
              poke to 92 >> pokeByteOff to 1 (hex (c `quot` 16)) >> pokeByteOff to 2 (hex (c `rem` 16))
              go (p `plusPtr` 1) (to `plusPtr` 3)
      hex :: Word8 -> Word8
      hex d = if d < 10 then 48 + d else 87 + d
  p <- room t (3 * size + 3)
  poke p 34
  to <- go (castPtr from) (p `plusPtr` 1)
  poke to 34 >> pokeByteOff to 1 (10 :: Word8)
  wrote t (to `plusPtr` 2)

-- Tables: things that the program mentions by their number, counted from 1. 0 is none.

-- | The entries' text, how many there are, and by unique number the things that have an entry.
data Table a = Table { text :: !Bytes, size :: !(IORef Int), seen :: !(IORef (I.IntMap [Entry a])) }

data Entry a = Entry !a !Int

-- | All that a program's file is made of. The memory is used again for the next one.
data Files = Files
  { body :: !Bytes
  , strings :: !(Table ()), modules :: !(Table Module), names :: !(Table Name)
  , tycons :: !(Table TyCon), cons :: !(Table DataCon), vars :: !(Table Id)
  }

newFiles :: IO Files
newFiles = Files <$> newBytes <*> table <*> table <*> table <*> table <*> table <*> table
  where table = Table <$> newBytes <*> newIORef 0 <*> newIORef I.empty

-- | The number of a thing, which gets an entry if none of those with its unique number is the same.
numbered :: Table a -> Int -> a -> (a -> Bool) -> IO () -> IO Int
numbered t key !x same write = do
  known <- readIORef (seen t)
  let old = I.findWithDefault [] key known
      find' = \case
        Entry y i : rest | same y -> pure i
                         | otherwise -> find' rest
        [] -> do
          write
          i <- (+ 1) <$> readIORef (size t)
          writeIORef (size t) i
          -- Writing the entry may have added others to the other tables, but not to this one.
          writeIORef (seen t) (I.insert key (Entry x i : old) known)
          pure i
  find' old
{-# INLINE numbered #-}

is :: a -> a -> Bool
is !a !b = isTrue# (reallyUnsafePtrEquality# a b)
{-# INLINE is #-}

keyOf :: Unique -> Int
keyOf = fromIntegral . getKey

string :: Files -> FastString -> IO Int
string f s = numbered (strings f) (uniqueOfFS s) () (const True) (quoted (text (strings f)) (bytesFS s))

module_ :: Files -> Module -> IO Int
module_ f m = numbered (modules f) (uniqueOfFS (moduleNameFS (moduleName m))) m (== m) (do
  unit <- string f (unitFS (moduleUnit m))
  this <- string f (moduleNameFS (moduleName m))
  int t unit >> int t this)
  where t = text (modules f)

-- | A name, by its number. A tidied variable keeps its unique number, so the text counts too.
name :: Files -> Name -> IO Int
name f n = numbered (names f) (keyOf (nameUnique n)) n same (do
  home <- maybe (pure 0) (module_ f) (nameModule_maybe n)
  occ <- string f (occNameMangledFS (nameOccName n))
  word t (getKey (nameUnique n)) >> int t home >> int t occ
  if isDataOcc (nameOccName n) then con t "Data"# else if isTvOcc (nameOccName n) then con t "TyVar"# else if isTcOcc (nameOccName n) then con t "TcCls"#
    else if isFieldOcc (nameOccName n) then con t "Field"# else con t "Var"#
  if isWiredInName n then con t "WiredIn"# else if isExternalName n then con t "External"# else if isSystemName n then con t "System"# else con t "Internal"#)
  where
    t = text (names f)
    same o = is o n || occNameMangledFS (nameOccName o) == occNameMangledFS (nameOccName n)

tycon :: Files -> TyCon -> IO Int
tycon f c = numbered (tycons f) (keyOf (tyConUnique c)) c same (do
  n <- name f (tyConName c)
  int t n >> int t (length (tyConDataCons c)) >> bool t (isEnumerationTyCon c))
  where
    t = text (tycons f)
    -- The type of an hs-boot file has no constructors.
    same o = is o c || length (tyConDataCons o) == length (tyConDataCons c)

dataCon :: Files -> DataCon -> IO Int
dataCon f c = numbered (cons f) (keyOf (nameUnique (dataConName c))) c (const True) $ do
  let ordinary = not (isUnboxedTupleDataCon c || isUnboxedSumDataCon c)
      types = map scaledThing (dataConRepArgTys c)
      t = text (cons f)
  this <- name f (dataConName c)
  worker <- name f (idName (dataConWorkId c))
  of' <- tycon f (dataConTyCon c)
  int t this >> int t worker >> int t (dataConTag c) >> int t of' >> int t (dataConRepArity c)
  if ordinary
    then list t (rep t) (concatMap typePrimRep types) >> list t (bool t . isMarkedStrict) (dataConRuntimeRepStrictness c)
    else int t 0 >> int t 0
  if isUnboxedTupleDataCon c then con t "UnboxedTuple"# else if isUnboxedSumDataCon c then con t "UnboxedSum"# else con t "Ordinary"#

-- | A variable. It can have several entries, because where it's used more may be known of it than where it's bound.
variable :: Files -> Id -> IO Int
variable f v = numbered (vars f) (keyOf (nameUnique (idName v))) v (is v) $ do
  let external = isExternalName (idName v)
      known = if external then idLFInfo_maybe v else Nothing
      reps = typePrimRep_maybe (idType v)
      t = text (vars f)
  -- These add to other tables only.
  this <- name f (idName v)
  int t this
  -- The binder of a `case` on an unboxed tuple holds nothing.
  rep t (case reps of Just [r] -> r; _ -> VoidRep)
  bool t (mightBeFunTy (idType v))
  bool t (mayHaveCafRefs (idCafInfo v))
  bool t (isDeadBinder v)
  int t (idArity v)
  int t (case known of Nothing | external -> idFunRepArity v; _ -> 0)
  maybe (int t 0) (\l -> int t 1 >> lfInfo f t l) known
  maybe (int t 0) (\(TagSig s) -> int t 1 >> tagInfo t s) (idTagSig_maybe v)
  case (isUnboxedTupleType (idType v), isUnboxedSumType (idType v), reps) of
    (tuple, sum_, Just l) | tuple || sum_ -> int t 1 >> bool t sum_ >> list t (rep t) l
    _ -> int t 0

tagInfo :: Bytes -> TagInfo -> IO ()
tagInfo t = \case
  TagDunno -> con t "Dunno"#
  TagTuple l -> con t "Tuple"# >> list t (tagInfo t) l
  TagProper -> con t "Proper"#
  TagTagged -> con t "Tagged"#

lfInfo :: Files -> Bytes -> LambdaFormInfo -> IO ()
lfInfo f t = \case
  LFReEntrant l arity none args -> do
    con t "ReEntrant"# >> isTop l >> int t arity >> bool t none
    case args of
      ArgSpec n -> con t "Spec"# >> int t n
      ArgGen live -> con t "Gen"# >> list t (bool t) live
      ArgUnknown -> con t "Unknown"#
  LFThunk l none upd form fun -> do
    con t "Thunk"# >> isTop l >> bool t none >> bool t upd
    case form of
      NonStandardThunk -> con t "NonStandard"#
      SelectorThunk n -> con t "Selector"# >> int t n
      ApThunk n -> con t "Ap"# >> int t n
    bool t fun
  LFCon c -> con t "Con"# >> dataCon f c >>= int t
  LFUnknown fun -> con t "Unknown"# >> bool t fun
  LFUnlifted -> con t "Unlifted"#
  LFLetNoEscape -> con t "LetNoEscape"#
  where isTop = bool t . \case TopLevel -> True; NotTopLevel -> False

-- Programs

-- | Writes the program of a stage as `fhc.exact.stg.Dump` reads it. The function gives the free variables that a closure notes.
writeProgram :: BinderP p ~ Id => Files -> FilePath -> String -> Module -> StgToCmmConfig -> [TyCon] -> (XRhsClosure p -> [Id]) -> [GenStgTopBinding p] -> IO ()
writeProgram f path stage m config types free program = do
  let Bytes b = body f
      empty :: Table a -> IO ()
      empty t = restart (text t) >> writeIORef (size t) 0 >> writeIORef (seen t) I.empty
      restart (Bytes t) = peek t >>= pokeElemOff t 1
  restart (Bytes b)
  empty (strings f) >> empty (modules f) >> empty (names f) >> empty (tycons f) >> empty (cons f) >> empty (vars f)
  let t = body f
  module_ f m >>= int t
  options t config
  list t (top f free) program
  list t (\c -> tycon f c >>= int t >> list t (dataCon f >=> int t) (tyConDataCons c)) types
  withBinaryFile path WriteMode $ \h -> do
    let line = hPutStr h
        put (Bytes p) = do
          from <- peek p
          to <- peekElemOff p 1
          hPutBuf h from (to `minusPtr` from)
        front :: String -> Table a -> IO ()
        front title x = readIORef (size x) >>= \n -> line (title ++ " " ++ show n ++ "\n") >> put (text x) >> line "\n"
    line ("stage " ++ stage ++ "\n")
    front "strings" (strings f) >> front "modules" (modules f) >> front "names" (names f)
    front "tycons" (tycons f) >> front "cons" (cons f) >> front "vars" (vars f)
    put t >> line "end\n"
  -- What was seen is garbage now.
  empty (strings f) >> empty (modules f) >> empty (names f) >> empty (tycons f) >> empty (cons f) >> empty (vars f)

-- | `fhc.exact.stg.Options`
options :: Bytes -> StgToCmmConfig -> IO ()
options t c = do
  mapM_ (bool t . ($ c))
    [ stgToCmmExtDynRefs, stgToCmmLoopification, stgToCmmFastPAPCalls, stgToCmmEagerBlackHole, stgToCmmOmitYields
    , stgToCmmDoBoundsCheck, stgToCmmOmitIfPragmas, (`stgToCmmAllowFMAInstr` FMAdd) ]
  int t (stgToCmmMaxInlAllocSize c)
  int t (maybe (-1) fromIntegral (stgToCmmBinBlobThresh c))

top :: BinderP p ~ Id => Files -> (XRhsClosure p -> [Id]) -> GenStgTopBinding p -> IO ()
top f free = \case
  StgTopLifted b -> con t "Bind"# >> bind f free b
  StgTopStringLit v s -> do
    con t "String"# >> variable f v >>= int t
    string f (mkFastStringByteString s) >>= int t
  where t = body f

bind :: BinderP p ~ Id => Files -> (XRhsClosure p -> [Id]) -> GenStgBinding p -> IO ()
bind f free = \case
  StgNonRec v r -> con t "NonRec"# >> variable f v >>= int t >> rhs f free r
  StgRec l -> con t "Rec"# >> list t (\(v, r) -> variable f v >>= int t >> rhs f free r) l
  where t = body f

rhs :: BinderP p ~ Id => Files -> (XRhsClosure p -> [Id]) -> GenStgRhs p -> IO ()
rhs f free = \case
  StgRhsClosure x _ upd params e _ -> do
    con t "Closure"# >> list t var' (free x)
    case upd of ReEntrant -> con t "ReEntrant"#; Updatable -> con t "Updatable"#; SingleEntry -> con t "SingleEntry"#
    list t var' params >> expr f free e
  StgRhsCon _ c _ _ args _ -> con t "Con"# >> dataCon f c >>= int t >> list t (arg f) args
  where
    t = body f
    var' = variable f >=> int t

expr :: BinderP p ~ Id => Files -> (XRhsClosure p -> [Id]) -> GenStgExpr p -> IO ()
expr f free = \case
  StgApp v args -> con t "App"# >> variable f v >>= int t >> list t (arg f) args
  StgLit l -> con t "Lit"# >> literal f l
  StgConApp c _ args tys -> do
    con t "ConApp"# >> dataCon f c >>= int t >> list t (arg f) args
    when (isUnboxedSumDataCon c) $ list t (rep t . slotPrimRep) (NE.tail (ubxSumRepType (map typePrimRep tys)))
  StgOpApp op args ty -> do
    -- The result of `raise#` and the like can have any rep.
    con t "OpApp"# >> operation f op >> list t (arg f) args >> list t (rep t) (fold (typePrimRep_maybe ty))
    maybe (pure 0) (tycon f) (tyConAppTyCon_maybe ty) >>= int t
  StgCase e v ty alts -> do
    con t "Case"# >> expr f free e >> variable f v >>= int t
    case ty of
      PolyAlt -> con t "Poly"#
      MultiValAlt n -> con t "MultiVal"# >> int t n
      AlgAlt c -> con t "Alg"# >> tycon f c >>= int t
      PrimAlt r -> con t "Prim"# >> rep t r
    list t (alt f free) alts
  StgLet _ b e -> con t "Let"# >> bind f free b >> expr f free e
  StgLetNoEscape _ b e -> con t "LetNoEscape"# >> bind f free b >> expr f free e
  StgTick _ e -> expr f free e
  where t = body f

alt :: BinderP p ~ Id => Files -> (XRhsClosure p -> [Id]) -> GenStgAlt p -> IO ()
alt f free (GenStgAlt c vs e) = do
  case c of
    DEFAULT -> con t "Default"#
    DataAlt d -> con t "Data"# >> dataCon f d >>= int t
    LitAlt l -> con t "Lit"# >> literal f l
  list t (variable f >=> int t) vs >> expr f free e
  where t = body f

arg :: Files -> StgArg -> IO ()
arg f = \case
  StgVarArg v -> con t "Var"# >> variable f v >>= int t
  StgLitArg l -> con t "Lit"# >> literal f l
  where t = body f

operation :: Files -> StgOp -> IO ()
operation f = \case
  StgPrimOp p -> con t "Prim"# >> int t (primOpTag p)
  StgPrimCallOp (PrimCall l u) -> con t "PrimCall"# >> string f l >>= int t >> string f (unitIdFS (toUnitId u)) >>= int t
  StgFCallOp (CCall (CCallSpec target conv safe)) ty -> do
    con t "Foreign"#
    case conv of
      CCallConv -> con t "CCall"#
      CApiConv -> con t "CApi"#
      StdCallConv -> con t "StdCall"#
      PrimCallConv -> con t "Prim"#
      JavaScriptCallConv -> con t "JavaScript"#
    case safe of PlaySafe -> con t "Safe"#; PlayInterruptible -> con t "Interruptible"#; PlayRisky -> con t "Unsafe"#
    case target of
      StaticTarget _ l u function -> do
        con t "Static"# >> string f l >>= int t
        maybe (int t 0) (\x -> int t 1 >> string f (unitIdFS (toUnitId x)) >>= int t) u
        bool t function
      DynamicTarget -> con t "Dynamic"#
    foreignArgs t ty
  where t = body f

-- | `collectStgFArgTypes` and `typeToStgFArgType` of GHC.StgToCmm.Foreign
foreignArgs :: Bytes -> Type -> IO ()
foreignArgs t = list t one . types
  where
    types = \case
      ForAllTy _ r -> types r
      FunTy { ft_arg = a, ft_res = r } -> a : types r
      _ -> []
    one a
      | c `elem` [arrayPrimTyCon, mutableArrayPrimTyCon] = con t "Array"#
      | c `elem` [smallArrayPrimTyCon, smallMutableArrayPrimTyCon] = con t "SmallArray"#
      | c `elem` [byteArrayPrimTyCon, mutableByteArrayPrimTyCon] = con t "ByteArray"#
      | otherwise = con t "Plain"#
      where c = tyConAppTyCon (unwrapType a)

literal :: Files -> Literal -> IO ()
literal f = \case
  LitChar c -> con t "Char"# >> int t (fromEnum c)
  LitNumber kind n -> do
    con t "Number"#
    case kind of
      LitNumBigNat -> error "fhc: a big number after CorePrep"
      LitNumInt -> con t "Int"#
      LitNumInt8 -> con t "Int8"#
      LitNumInt16 -> con t "Int16"#
      LitNumInt32 -> con t "Int32"#
      LitNumInt64 -> con t "Int64"#
      LitNumWord -> con t "Word"#
      LitNumWord8 -> con t "Word8"#
      LitNumWord16 -> con t "Word16"#
      LitNumWord32 -> con t "Word32"#
      LitNumWord64 -> con t "Word64"#
    if n < 0 then int t (fromInteger n) else word t (fromInteger n)
  LitString s -> con t "String"# >> string f (mkFastStringByteString s) >>= int t
  LitNullAddr -> con t "NullAddr"#
  LitRubbish _ r -> case runtimeRepPrimRep (error "fhc: a rubbish literal") r of
    [x] -> con t "Rubbish"# >> rep t x
    l -> con t "MultiRubbish"# >> list t (rep t) l
  LitFloat r -> con t "Float"# >> word t (fromIntegral (castFloatToWord32 (fromRational r))) >> bool t (r == 0)
  LitDouble r -> con t "Double"# >> word t (castDoubleToWord64 (fromRational r)) >> bool t (r == 0)
  LitLabel s n kind -> do
    con t "Label"# >> string f s >>= int t
    int t (maybe (-1) id n) >> bool t (case kind of IsFunction -> True; IsData -> False)
  where t = body f

rep :: Bytes -> PrimRep -> IO ()
rep t = \case
  VoidRep -> con t "Void"#
  BoxedRep Nothing -> con t "Boxed"#
  BoxedRep (Just Lifted) -> con t "Lifted"#
  BoxedRep (Just Unlifted) -> con t "Unlifted"#
  Int8Rep -> con t "Int8"#
  Int16Rep -> con t "Int16"#
  Int32Rep -> con t "Int32"#
  Int64Rep -> con t "Int64"#
  IntRep -> con t "Int"#
  Word8Rep -> con t "Word8"#
  Word16Rep -> con t "Word16"#
  Word32Rep -> con t "Word32"#
  Word64Rep -> con t "Word64"#
  WordRep -> con t "Word"#
  AddrRep -> con t "Addr"#
  FloatRep -> con t "Float"#
  DoubleRep -> con t "Double"#
  VecRep n e -> con t "Vec"# >> int t n >> int t (fromEnum e)
#else
  () where
#endif
