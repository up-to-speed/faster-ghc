{-# LANGUAGE GADTs #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | Writes Cmm as `fhc.exact.cmm` declares it (src/exact/cmm/cmm.blood): the groups that `cmmPipeline` gets, and the raw
-- groups that the native code generator gets. `src/exact/cmm/read.blood` reads both.
module Cmm (Seen (..), Options (..), writeCmm, writeRaw) where

import qualified Data.ByteString as B
import qualified Data.ByteString.Builder as BB
import Data.Bits ((.&.))
import Data.IORef
import Data.Word (Word64)
import GHC.Float (castDoubleToWord64, castFloatToWord32)

import GHC.Builtin.PrimOps (primOpOcc)
import GHC.Cmm hiding (node)
import qualified GHC.Cmm.CLabel as G
import GHC.Cmm.Dataflow.Block hiding (firstNode, lastNode)
import GHC.Cmm.Dataflow.Collections
import GHC.Cmm.Dataflow.Label (Label, LabelMap)
import GHC.Cmm.Switch
import GHC.Data.FastString
import GHC.Runtime.Heap.Layout
import GHC.Types.Basic (FunctionOrData (..))
import GHC.Types.ForeignCall (CCallConv (..))
import GHC.Types.Id (idCafInfo, idName)
import GHC.Types.Id.Info (mayHaveCafRefs)
import GHC.Types.Name.Occurrence (occNameFS)
import GHC.Types.Unique (getUnique)
import GHC.Unit.Module (Module)
import GHC.Unit.Types (unitIdFS)

import CLabelRep (view)
import CodeGen (Node (..))
import qualified CLabelRep as L
import Out

-- | A group, and GHC's unique counter when the next stage got it and when that stage was done with it.
data Seen a = Seen !Word64 !Word64 a

-- | What GHC's options tell `cmmPipeline`: `-fexternal-dynamic-refs`, and whether any pass of `-O` is on.
data Options = Options { external, optimize :: !Bool }

data W = W { out :: !Out, labels :: !(Table G.CLabel) }

-- | The table `supply` has the nodes of StgToCmm's supply of uniques in the order of their numbers: the number, that of the node
-- above, and whether it is the right one of the two below that. The last nodes got their numbers from being written here.
writeCmm :: FilePath -> Options -> IORef [Node] -> Maybe Module -> [Seen CmmGroup] -> IO ()
writeCmm path options nodes = write path "cmm" [supply] (\o -> bool o (external options) >> bool o (optimize options)) $ \w -> \case
  CmmProc info lbl live g -> do
    let o = out w
        StackInfo arg_space do_layout = stack_info info
    new o "Proc"
    list o (\(b, t) -> block o b >> infoTable w t) (mapToList (info_tbls info))
    int o arg_space >> bool o do_layout
    proc w lbl live g
  CmmData sec st -> data_ w sec st

  where
    supply = do
      ns <- readIORef nodes
      let entry_ (Node u above right) = BB.word64Dec (number u) <> " " <> BB.word64Dec (number above) <> (if right then " 1\n" else " 0\n")
      return (Front "supply" (length ns) (foldl (\b n -> entry_ n <> b) mempty ns))
    -- Without the tag.
    number u = u .&. 0xffffffffffffff

writeRaw :: FilePath -> Maybe Module -> [Seen RawCmmGroup] -> IO ()
writeRaw path = write path "rawcmm" [] (const (return ())) $ \w -> \case
  CmmProc infos lbl live g -> do
    let o = out w
        raw :: RawCmmStatics -> IO ()
        raw (CmmStaticsRaw l items) = label w l >> list o (static w) items
    new o "RawProc"
    list o (\(b, st) -> line o >> block o b >> raw st) (mapToList (infos :: LabelMap RawCmmStatics))
    proc w lbl live g
  CmmData sec st -> data_ w sec st

write
  :: FilePath -> String -> [IO Front] -> (Out -> IO ()) -> (W -> GenCmmDecl d h g -> IO ()) -> Maybe Module
  -> [Seen (GenCmmGroup d h g)] -> IO ()
write path stage tables options decl m groups = do
  o <- newOut
  ls <- newTable
  maybe (int o 0) (module_ o) m
  options o
  list o (\(Seen before after g) -> do
    new o "Group" >> word o before >> word o after
    list o (decl (W o ls)) g) groups
  -- The tables' text is complete only now.
  sequence (tables ++ [front "labels" ls]) >>= finish o path stage

proc :: W -> G.CLabel -> [GlobalReg] -> CmmGraph -> IO ()
proc w lbl live g = do
  let o = out w
  label w lbl
  list o (globalReg o) live
  block o (g_entry g)
  list o (blockBody w) (toBlockList g)

data_ :: W -> Section -> GenCmmStatics a -> IO ()
data_ w (Section kind lbl) st = do
  let o = out w
  new o "Data"
  con o $ case kind of
    Text -> "Text"
    Data -> "Data"
    ReadOnlyData -> "ReadOnlyData"
    RelocatableReadOnlyData -> "RelocatableReadOnlyData"
    UninitialisedData -> "UninitialisedData"
    InitArray -> "InitArray"
    FiniArray -> "FiniArray"
    CString -> "CString"
    OtherSection s -> error ("stages: section " ++ s)
  label w lbl
  case st of
    CmmStatics l info _ccs payload extra -> do
      con o "Closure" >> label w l >> infoTable w info
      list o (literal w) payload >> list o (literal w) extra
    CmmStaticsRaw l items -> con o "Raw" >> label w l >> list o (static w) items

static :: W -> CmmStatic -> IO ()
static w = \case
  CmmStaticLit l -> con o "Lit" >> literal w l
  CmmUninitialised n -> con o "Uninitialised" >> int o n
  CmmString s -> con o "String" >> bytes o s
  -- The file is still there: it lives as long as the module's other temporary files.
  CmmFileEmbed path _ -> con o "FileEmbed" >> B.readFile path >>= bytes o
  where o = out w

infoTable :: W -> CmmInfoTable -> IO ()
infoTable w (CmmInfoTable lbl rep_ prof srt clo) = do
  let o = out w
  case prof of
    NoProfilingInfo -> pure ()
    ProfilingInfo {} -> error "stages: profiling"
  new o "" >> label w lbl
  rep o rep_
  maybe (int o 0) (label w) srt
  case clo of
    Nothing -> int o 0 >> bool o False
    Just (id_, _ccs) -> name o (idName id_) >> bool o (mayHaveCafRefs (idCafInfo id_))

rep :: Out -> SMRep -> IO ()
rep o = \case
  HeapRep static_ ptrs nonptrs kind -> do
    con o "Heap" >> bool o static_ >> int o ptrs >> int o nonptrs
    case kind of
      Constr tag descr -> con o "Constr" >> int o tag >> bytes o descr
      Fun arity descr -> con o "Fun" >> int o arity >> case descr of
        ArgSpec n -> con o "Spec" >> int o n
        ArgGen live -> con o "Gen" >> list o (bool o) live
        ArgUnknown -> con o "Unknown"
      Thunk -> con o "Thunk"
      ThunkSelector off -> con o "ThunkSelector" >> int o off
      BlackHole -> con o "BlackHole"
      IndStatic -> con o "IndStatic"
  ArrayPtrsRep ptrs cards -> con o "ArrayPtrs" >> int o ptrs >> int o cards
  SmallArrayPtrsRep ptrs -> con o "SmallArrayPtrs" >> int o ptrs
  ArrayWordsRep ws -> con o "ArrayWords" >> int o ws
  StackRep live -> con o "Stack" >> list o (bool o) live
  RTSRep tag r -> con o "Rts" >> int o tag >> rep o r

-- Blocks and statements

block :: Out -> Label -> IO ()
block o = unique o . getUnique

optBlock :: Out -> Maybe Label -> IO ()
optBlock o = maybe (int o 0) (block o)

blockBody :: W -> CmmBlock -> IO ()
blockBody w b = do
  let o = out w
      (CmmEntry id_ _, middle, last_) = blockSplit b
  new o "" >> block o id_
  list o (node w) (blockToList middle)
  lastNode w last_

node :: W -> CmmNode O O -> IO ()
node w = \case
  CmmComment s -> new o "Comment" >> faststr o s
  CmmTick _ -> new o "Tick"
  CmmUnwind _ -> new o "Unwind"
  CmmAssign r e -> new o "Assign" >> reg o r >> expr w e
  CmmStore a e al -> new o "Store" >> expr w a >> expr w e >> align o al
  CmmUnsafeForeignCall t rs as -> new o "UnsafeCall" >> target w t >> list o (localReg o) rs >> list o (expr w) as
  where o = out w

lastNode :: W -> CmmNode O C -> IO ()
lastNode w = \case
  CmmBranch l -> new o "Branch" >> block o l
  CmmCondBranch e t f l -> do
    new o "CondBranch" >> expr w e >> block o t >> block o f
    con o (case l of Nothing -> "Unknown"; Just True -> "Yes"; Just False -> "No")
  CmmSwitch e ids -> do
    new o "Switch" >> expr w e >> bool o (switchTargetsSigned ids)
    let (lo, hi) = switchTargetsRange ids
    integer o lo >> integer o hi >> optBlock o (switchTargetsDefault ids)
    list o (\(v, l) -> integer o v >> block o l) (switchTargetsCases ids)
  CmmCall t k regs args ret_args ret_off -> do
    new o "Call" >> expr w t >> optBlock o k >> list o (globalReg o) regs
    int o args >> int o ret_args >> int o ret_off
  CmmForeignCall t rs as k ret_args ret_off intr -> do
    new o "ForeignCall" >> target w t >> list o (localReg o) rs >> list o (expr w) as
    block o k >> int o ret_args >> int o ret_off >> bool o intr
  where o = out w

target :: W -> ForeignTarget -> IO ()
target w = \case
  ForeignTarget e (ForeignConvention conv args results ret) -> do
    con o "Foreign" >> expr w e
    con o $ case conv of
      CCallConv -> "CCall"
      CApiConv -> "CApi"
      StdCallConv -> "StdCall"
      PrimCallConv -> "Prim"
      JavaScriptCallConv -> "JavaScript"
    list o hint args >> list o hint results
    bool o (case ret of CmmMayReturn -> True; CmmNeverReturns -> False)
  PrimTarget op -> con o "Prim" >> callish o op
  where
    o = out w
    hint h = con o (case h of NoHint -> "None"; AddrHint -> "Addr"; SignedHint -> "Signed")

-- Expressions

expr :: W -> CmmExpr -> IO ()
expr w = \case
  CmmLit l -> con o "Lit" >> literal w l
  CmmLoad a t al -> con o "Load" >> expr w a >> type_ o t >> align o al
  CmmReg r -> con o "Reg" >> reg o r
  CmmMachOp op as -> con o "MachOp" >> machOp o op >> list o (expr w) as
  CmmStackSlot a off -> do
    con o "StackSlot"
    case a of Old -> con o "Old"; Young b -> con o "Young" >> block o b
    int o off
  CmmRegOff r off -> con o "RegOff" >> reg o r >> int o off
  where o = out w

literal :: W -> CmmLit -> IO ()
literal w = \case
  CmmInt n wd -> con o "Int" >> integer o n >> width o wd
  CmmFloat r wd -> do
    con o "Float"
    word o $ case wd of
      W32 -> fromIntegral (castFloatToWord32 (fromRational r))
      W64 -> castDoubleToWord64 (fromRational r)
      _ -> error "stages: the width of a float"
    bool o (r == 0) >> width o wd
  CmmVec ls -> con o "Vec" >> list o (literal w) ls
  CmmLabel l -> con o "Label" >> label w l
  CmmLabelOff l off -> con o "LabelOff" >> label w l >> int o off
  CmmLabelDiffOff l m off wd -> con o "LabelDiffOff" >> label w l >> label w m >> int o off >> width o wd
  CmmBlock b -> con o "Block" >> block o b
  CmmHighStackMark -> con o "HighStackMark"
  where o = out w

align :: Out -> AlignmentSpec -> IO ()
align o a = con o (case a of NaturallyAligned -> "Natural"; Unaligned -> "Unaligned")

width :: Out -> Width -> IO ()
width o = shown o

shown :: Show a => Out -> a -> IO ()
shown o = con o . BB.string7 . show

type_ :: Out -> CmmType -> IO ()
type_ o t
  | isVecType t = scalar (vecElemType t) >> int o (vecLength t)
  | otherwise = scalar t >> int o 0
  where
    scalar s = do
      con o (if isGcPtrType s then "GcPtr" else if isFloatType s then "Float" else "Bits")
      width o (typeWidth s)

localReg :: Out -> LocalReg -> IO ()
localReg o (LocalReg u t) = unique o u >> type_ o t

reg :: Out -> CmmReg -> IO ()
reg o = \case
  CmmLocal r -> con o "Local" >> localReg o r
  CmmGlobal (GlobalRegUse r t) -> con o "Global" >> globalReg o r >> type_ o t

globalReg :: Out -> GlobalReg -> IO ()
globalReg o = \case
  VanillaReg n -> con o "Vanilla" >> int o n
  FloatReg n -> con o "Float" >> int o n
  DoubleReg n -> con o "Double" >> int o n
  LongReg n -> con o "Long" >> int o n
  XmmReg n -> con o "Xmm" >> int o n
  YmmReg n -> con o "Ymm" >> int o n
  ZmmReg n -> con o "Zmm" >> int o n
  r -> shown o r

machOp :: Out -> MachOp -> IO ()
machOp o = \case
  MO_Add w -> one "Add" w
  MO_Sub w -> one "Sub" w
  MO_Eq w -> one "Eq" w
  MO_Ne w -> one "Ne" w
  MO_Mul w -> one "Mul" w
  MO_S_MulMayOflo w -> one "SMulMayOflo" w
  MO_S_Quot w -> one "SQuot" w
  MO_S_Rem w -> one "SRem" w
  MO_S_Neg w -> one "SNeg" w
  MO_U_Quot w -> one "UQuot" w
  MO_U_Rem w -> one "URem" w
  MO_S_Ge w -> one "SGe" w
  MO_S_Le w -> one "SLe" w
  MO_S_Gt w -> one "SGt" w
  MO_S_Lt w -> one "SLt" w
  MO_U_Ge w -> one "UGe" w
  MO_U_Le w -> one "ULe" w
  MO_U_Gt w -> one "UGt" w
  MO_U_Lt w -> one "ULt" w
  MO_F_Add w -> one "FAdd" w
  MO_F_Sub w -> one "FSub" w
  MO_F_Neg w -> one "FNeg" w
  MO_F_Mul w -> one "FMul" w
  MO_F_Quot w -> one "FQuot" w
  MO_FMA sign w -> do
    con o "Fma"
    con o (case sign of FMAdd -> "MAdd"; FMSub -> "MSub"; FNMAdd -> "NMAdd"; FNMSub -> "NMSub")
    width o w
  MO_F_Eq w -> one "FEq" w
  MO_F_Ne w -> one "FNe" w
  MO_F_Ge w -> one "FGe" w
  MO_F_Le w -> one "FLe" w
  MO_F_Gt w -> one "FGt" w
  MO_F_Lt w -> one "FLt" w
  MO_And w -> one "And" w
  MO_Or w -> one "Or" w
  MO_Xor w -> one "Xor" w
  MO_Not w -> one "Not" w
  MO_Shl w -> one "Shl" w
  MO_U_Shr w -> one "UShr" w
  MO_S_Shr w -> one "SShr" w
  MO_SF_Conv a b -> two "SFConv" a b
  MO_FS_Conv a b -> two "FSConv" a b
  MO_SS_Conv a b -> two "SSConv" a b
  MO_UU_Conv a b -> two "UUConv" a b
  MO_XX_Conv a b -> two "XXConv" a b
  MO_FF_Conv a b -> two "FFConv" a b
  MO_AlignmentCheck n w -> con o "AlignmentCheck" >> int o n >> width o w
  _ -> error "stages: a vector operation"
  where
    one c w = con o c >> width o w
    two c a b = con o c >> width o a >> width o b

callish :: Out -> CallishMachOp -> IO ()
callish o = \case
  MO_F64_Pwr -> math "Pwr" True
  MO_F64_Sin -> math "Sin" True
  MO_F64_Cos -> math "Cos" True
  MO_F64_Tan -> math "Tan" True
  MO_F64_Sinh -> math "Sinh" True
  MO_F64_Cosh -> math "Cosh" True
  MO_F64_Tanh -> math "Tanh" True
  MO_F64_Asin -> math "Asin" True
  MO_F64_Acos -> math "Acos" True
  MO_F64_Atan -> math "Atan" True
  MO_F64_Asinh -> math "Asinh" True
  MO_F64_Acosh -> math "Acosh" True
  MO_F64_Atanh -> math "Atanh" True
  MO_F64_Log -> math "Log" True
  MO_F64_Log1P -> math "Log1P" True
  MO_F64_Exp -> math "Exp" True
  MO_F64_ExpM1 -> math "ExpM1" True
  MO_F64_Fabs -> math "Fabs" True
  MO_F64_Sqrt -> math "Sqrt" True
  MO_F32_Pwr -> math "Pwr" False
  MO_F32_Sin -> math "Sin" False
  MO_F32_Cos -> math "Cos" False
  MO_F32_Tan -> math "Tan" False
  MO_F32_Sinh -> math "Sinh" False
  MO_F32_Cosh -> math "Cosh" False
  MO_F32_Tanh -> math "Tanh" False
  MO_F32_Asin -> math "Asin" False
  MO_F32_Acos -> math "Acos" False
  MO_F32_Atan -> math "Atan" False
  MO_F32_Asinh -> math "Asinh" False
  MO_F32_Acosh -> math "Acosh" False
  MO_F32_Atanh -> math "Atanh" False
  MO_F32_Log -> math "Log" False
  MO_F32_Log1P -> math "Log1P" False
  MO_F32_Exp -> math "Exp" False
  MO_F32_ExpM1 -> math "ExpM1" False
  MO_F32_Fabs -> math "Fabs" False
  MO_F32_Sqrt -> math "Sqrt" False
  MO_UF_Conv w -> one "UFConv" w
  MO_S_Mul2 w -> one "SMul2" w
  MO_S_QuotRem w -> one "SQuotRem" w
  MO_U_QuotRem w -> one "UQuotRem" w
  MO_U_QuotRem2 w -> one "UQuotRem2" w
  MO_Add2 w -> one "Add2" w
  MO_AddWordC w -> one "AddWordC" w
  MO_SubWordC w -> one "SubWordC" w
  MO_AddIntC w -> one "AddIntC" w
  MO_SubIntC w -> one "SubIntC" w
  MO_U_Mul2 w -> one "UMul2" w
  MO_ReadBarrier -> con o "ReadBarrier"
  MO_WriteBarrier -> con o "WriteBarrier"
  MO_Touch -> con o "Touch"
  MO_Prefetch_Data n -> con o "PrefetchData" >> int o n
  MO_Memcpy n -> con o "Memcpy" >> int o n
  MO_Memset n -> con o "Memset" >> int o n
  MO_Memmove n -> con o "Memmove" >> int o n
  MO_Memcmp n -> con o "Memcmp" >> int o n
  MO_PopCnt w -> one "PopCnt" w
  MO_Pdep w -> one "Pdep" w
  MO_Pext w -> one "Pext" w
  MO_Clz w -> one "Clz" w
  MO_Ctz w -> one "Ctz" w
  MO_BSwap w -> one "BSwap" w
  MO_BRev w -> one "BRev" w
  MO_AtomicRMW w op -> do
    one "AtomicRMW" w
    con o $ case op of
      AMO_Add -> "Add"
      AMO_Sub -> "Sub"
      AMO_And -> "And"
      AMO_Nand -> "Nand"
      AMO_Or -> "Or"
      AMO_Xor -> "Xor"
  MO_AtomicRead w ord_ -> one "AtomicRead" w >> ordering ord_
  MO_AtomicWrite w ord_ -> one "AtomicWrite" w >> ordering ord_
  MO_Cmpxchg w -> one "Cmpxchg" w
  MO_Xchg w -> one "Xchg" w
  MO_SuspendThread -> con o "SuspendThread"
  MO_ResumeThread -> con o "ResumeThread"
  op -> error ("stages: an operation of 32-bit machines, " ++ show op)
  where
    one c w = con o c >> width o w
    math c double = con o "Math" >> con o c >> bool o double
    ordering m = con o $ case m of
      MemOrderRelaxed -> "Relaxed"
      MemOrderAcquire -> "Acquire"
      MemOrderRelease -> "Release"
      MemOrderSeqCst -> "SeqCst"

-- Labels

label :: W -> G.CLabel -> IO ()
label w l = labelId w l >>= int (out w)

labelId :: W -> G.CLabel -> IO Int
labelId w l = entry (out w) (labels w) l $ \o -> case view l of
  -- The info table of a block. Its name is made up from the block's number.
  L.IdLabel n _ L.BlockInfoTable -> con o "BlockInfo" >> unique o (getUnique n)
  L.IdLabel n caf part -> do
    con o "Id" >> name o n >> bool o (mayHaveCafRefs caf)
    con o $ case part of
      L.Closure -> "Closure"
      L.InfoTable -> "InfoTable"
      L.Entry -> "Entry"
      L.Slow -> "Slow"
      L.LocalInfoTable -> "LocalInfoTable"
      L.LocalEntry -> "LocalEntry"
      L.ConEntry G.DefinitionSite -> "ConEntry"
      L.ConInfoTable G.DefinitionSite -> "ConInfoTable"
      L.ClosureTable -> "ClosureTable"
      L.Bytes -> "Bytes"
      _ -> error "stages: a label of -ticky or -fdistinct-constructor-tables"
  L.CmmLabel unit (G.NeedExternDecl ext) text part -> do
    con o "Cmm" >> faststr o (unitIdFS unit) >> bool o ext >> faststr o text
    con o $ case part of
      L.CmmInfo -> "Info"
      L.CmmEntry -> "Entry"
      L.CmmRetInfo -> "RetInfo"
      L.CmmRet -> "Ret"
      L.CmmData -> "Data"
      L.CmmCode -> "Code"
      L.CmmClosure -> "Closure"
      L.CmmPrimCall -> "PrimCall"
  L.RtsLabel part -> con o "Rts" >> case part of
    L.RtsSelectorInfoTable upd off -> con o "SelectorInfo" >> bool o upd >> int o off
    L.RtsSelectorEntry upd off -> con o "SelectorEntry" >> bool o upd >> int o off
    L.RtsApInfoTable upd n -> con o "ApInfo" >> bool o upd >> int o n
    L.RtsApEntry upd n -> con o "ApEntry" >> bool o upd >> int o n
    L.RtsUnpackCStringInfoTable -> con o "UnpackCStringInfo"
    L.RtsUnpackCStringUtf8InfoTable -> con o "UnpackCStringUtf8Info"
    L.RtsPrimOp op -> con o "PrimOp" >> faststr o (occNameFS (primOpOcc op))
    L.RtsApFast (NonDetFastString pat) -> con o "ApFast" >> faststr o pat
    L.RtsSlowFastTickyCtr _ -> error "stages: a label of -ticky"
  L.LocalBlockLabel u -> con o "LocalBlock" >> unique o u
  L.ForeignLabel text suffix source kind -> do
    con o "Foreign" >> faststr o text >> int o (maybe (-1) id suffix)
    case source of
      G.ForeignLabelInPackage u -> con o "InPackage" >> faststr o (unitIdFS u)
      G.ForeignLabelInExternalPackage -> con o "External"
      G.ForeignLabelInThisPackage -> con o "ThisPackage"
    bool o (case kind of IsFunction -> True; IsData -> False)
  L.AsmTempLabel u -> con o "AsmTemp" >> unique o u
  L.AsmTempDerivedLabel base suffix -> do
    b <- labelId w base
    con o "AsmTempDerived" >> int o b >> faststr o suffix
  L.StringLitLabel u -> con o "StringLit" >> unique o u
  L.ModuleLabel m kind -> do
    con o "Module" >> module_ o m
    case kind of
      L.MLK_Initializer (LexicalFastString s) -> con o "Initializer" >> faststr o s
      L.MLK_InitializerArray -> con o "InitializerArray"
      L.MLK_Finalizer (LexicalFastString s) -> con o "Finalizer" >> faststr o s
      L.MLK_FinalizerArray -> con o "FinalizerArray"
      L.MLK_IPEBuffer -> con o "IpeBuffer"
  L.HpcTicksLabel m -> con o "HpcTicks" >> module_ o m
  L.SRTLabel u -> con o "Srt" >> unique o u
  L.LargeBitmapLabel u -> con o "LargeBitmap" >> unique o u
  L.CC_Label _ -> error "stages: a label of -prof"
  L.CCS_Label _ -> error "stages: a label of -prof"
  L.IPE_Label _ -> error "stages: a label of -finfo-table-map"
  _ -> error "stages: a label that only the native code generator makes"

