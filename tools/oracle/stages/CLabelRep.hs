{-# OPTIONS_GHC -O1 #-}
-- | GHC keeps the constructors of CLabel to itself. This is a copy of the declarations in
-- GHC.Cmm.CLabel (9.8.4); `view` relies on the two being laid out alike.
module CLabelRep where

import GHC.Builtin.PrimOps (PrimOp)
import qualified GHC.Cmm.CLabel as G
import GHC.Data.FastString
import GHC.Types.Basic (FunctionOrData)
import GHC.Types.CostCentre
import GHC.Types.Id.Info (CafInfo)
import GHC.Types.Name (Name)
import GHC.Types.Unique (Unique)
import GHC.Unit.Types
import Unsafe.Coerce (unsafeCoerce)

data CLabel
  = IdLabel Name CafInfo IdLabelInfo
  | CmmLabel UnitId G.NeedExternDecl FastString CmmLabelInfo
  | RtsLabel RtsLabelInfo
  | LocalBlockLabel {-# UNPACK #-} !Unique
  | ForeignLabel FastString (Maybe Int) G.ForeignLabelSource FunctionOrData
  | AsmTempLabel {-# UNPACK #-} !Unique
  | AsmTempDerivedLabel G.CLabel FastString
  | StringLitLabel {-# UNPACK #-} !Unique
  | CC_Label CostCentre
  | CCS_Label CostCentreStack
  | IPE_Label G.InfoProvEnt
  | ModuleLabel !Module ModuleLabelKind
  | DynamicLinkerLabel G.DynamicLinkerLabelInfo G.CLabel
  | PicBaseLabel
  | DeadStripPreventer G.CLabel
  | HpcTicksLabel Module
  | SRTLabel {-# UNPACK #-} !Unique
  | LargeBitmapLabel {-# UNPACK #-} !Unique

data ModuleLabelKind
  = MLK_Initializer LexicalFastString
  | MLK_InitializerArray
  | MLK_Finalizer LexicalFastString
  | MLK_FinalizerArray
  | MLK_IPEBuffer

data TickyIdInfo = TickyRednCounts | TickyInferedTag !Unique

data IdLabelInfo
  = Closure
  | InfoTable
  | Entry
  | Slow
  | LocalInfoTable
  | LocalEntry
  | IdTickyInfo !TickyIdInfo
  | ConEntry G.ConInfoTableLocation
  | ConInfoTable G.ConInfoTableLocation
  | ClosureTable
  | Bytes
  | BlockInfoTable

data RtsLabelInfo
  = RtsSelectorInfoTable Bool Int
  | RtsSelectorEntry Bool Int
  | RtsApInfoTable Bool Int
  | RtsApEntry Bool Int
  | RtsUnpackCStringInfoTable
  | RtsUnpackCStringUtf8InfoTable
  | RtsPrimOp PrimOp
  | RtsApFast NonDetFastString
  | RtsSlowFastTickyCtr String

data CmmLabelInfo
  = CmmInfo
  | CmmEntry
  | CmmRetInfo
  | CmmRet
  | CmmData
  | CmmCode
  | CmmClosure
  | CmmPrimCall

view :: G.CLabel -> CLabel
view = unsafeCoerce
