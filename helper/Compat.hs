{-# LANGUAGE CPP #-}
{-# LANGUAGE LambdaCase #-}
-- | What differs between the GHC versions the exporter is built with: 9.6, 9.8 and 9.10.
module Compat
  ( among, liftedRep, isLiftedRep, selectorField, labelText, sourceText, mangledText, space, methodClass
  , Piece (..), pieces, declarationWarning, moduleWarning, isOrphanFamily, sourceMark, WhereFrom (..)
  ) where

import Data.List (intercalate)
import Data.Word

import GHC.Core.Class (Class)
import GHC.Core.DataCon (HsSrcBang (..), SrcStrictness (..), SrcUnpackedness (..))
import GHC.Core.FamInstEnv (FamInst (..))
import GHC.Core.TyCon (PrimRep (..))
import GHC.Data.FastString
import GHC.Hs.Doc (hsDocString)
import GHC.Hs.Extension (GhcRn)
import GHC.Types.Avail
import GHC.Types.FieldLabel
import GHC.Types.Id
import GHC.Types.Id.Info
import GHC.Types.Name
import GHC.Types.SourceText (StringLiteral (..))
import GHC.Types.SrcLoc
import GHC.Unit
import GHC.Unit.Module.ModIface
import GHC.Unit.Module.Warnings
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
import GHC.Core (isOrphan)
import GHC.Iface.Load (WhereFrom (..))
import GHC.Iface.Syntax (fromIfaceWarnings)
import GHC.Types.Basic (Levity (..))
import GHC.Types.Unique.Map
#else
import Data.List (find)
import qualified Data.Map.Strict as M
import GHC.Core.FVs (orphNamesOfTypes)
import GHC.Core.PatSyn (patSynFieldLabels)
import GHC.Core.TyCon (tyConFieldLabels)
import GHC.Tc.Types (WhereFrom (..))
import GHC.Types.Name.Set (nameSetElemsStable)
import Language.Haskell.Syntax.Basic (FieldLabelString (..))
#endif

-- | Looks a unit up in one of the tables of `UnitState`.
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
among :: UniqMap UnitId a -> UnitId -> Maybe a
among = lookupUniqMap
#else
among :: M.Map UnitId a -> UnitId -> Maybe a
among = flip M.lookup
#endif

-- | A pointer to a value that may be unevaluated.
liftedRep :: PrimRep
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
liftedRep = BoxedRep (Just Lifted)
#else
liftedRep = LiftedRep
#endif

isLiftedRep :: PrimRep -> Bool
isLiftedRep = (== liftedRep)

-- | The field that a record selector selects.
selectorField :: Id -> Maybe FieldLabel
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
selectorField x = case idDetails x of
  RecSelId { sel_fieldLabel = l } -> Just l
  _ -> Nothing
#else
selectorField x = case idDetails x of
  RecSelId { sel_tycon = RecSelData tc } -> find mine (tyConFieldLabels tc)
  RecSelId { sel_tycon = RecSelPatSyn ps } -> find mine (patSynFieldLabels ps)
  _ -> Nothing
  where mine l = flSelector l == idName x
#endif

labelText :: FieldLabel -> FastString
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
labelText = occNameFS . getOccName . flSelector
#else
labelText = field_label . flLabel
#endif

-- | A function's name as users write it. Until 9.8, the selector of a duplicate field had another.
sourceText :: Id -> FastString
sourceText x = maybe (occNameFS (getOccName x)) labelText (selectorField x)

-- | A name as symbols spell it, before z-encoding.
mangledText :: OccName -> FastString
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
mangledText = occNameMangledFS
#else
mangledText = occNameFS
#endif

-- | The class that a function is a method of.
methodClass :: Id -> Maybe Class
methodClass x = case idDetails x of
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
  ClassOpId c _ -> Just c
#else
  ClassOpId c -> Just c
#endif
  _ -> Nothing

-- | The namespace of a name, numbered as in ENTS.
space :: OccName -> Word32
space o
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
  | isFieldOcc o = 4
#endif
  | isTcOcc o = 3
  | isDataOcc o = 2
  | otherwise = 1

-- | Something exported: what it is, the name users write and the namespace of that name.
data Piece = Piece { pName :: !Name, pText :: !FastString, pSpace :: !Word32 }

-- | The type or class something was exported under, and what was exported.
pieces :: AvailInfo -> (Maybe Name, [Piece])
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
pieces (Avail n) = (Nothing, [piece n])
pieces (AvailTC p ns) = (Just p, map piece ns)
#else
pieces (Avail g) = (Nothing, [gre g])
pieces (AvailTC p gs) = (Just p, map gre gs)

gre :: GreName -> Piece
gre (NormalGreName n) = piece n
gre (FieldGreName l) = Piece (flSelector l) (labelText l) 4
#endif

piece :: Name -> Piece
piece n = Piece n (occNameFS (nameOccName n)) (space (nameOccName n))

-- | What a DEPRECATED or WARNING pragma says about a declaration.
declarationWarning :: ModIface -> OccName -> Maybe String
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
declarationWarning i o = warningText <$> mi_decl_warn_fn (mi_final_exts i) o
#else
declarationWarning i o = warningText <$> mi_warn_fn (mi_final_exts i) o
#endif

-- | What such a pragma says about a whole module.
moduleWarning :: ModIface -> Maybe String
moduleWarning i = case warnings of
  WarnAll w -> Just (warningText w)
  _ -> Nothing
  where
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
    warnings = fromIfaceWarnings (mi_warns i)
#else
    warnings = mi_warns i
#endif

-- | `D` or `W`, then the message.
warningText :: WarningTxt GhcRn -> String
warningText = \case
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
  WarningTxt _ _ ds -> 'W' : text ds
#else
  WarningTxt _ ds -> 'W' : text ds
#endif
  DeprecatedTxt _ ds -> 'D' : text ds
  where text = intercalate "\n" . map (unpackFS . sl_fs . hsDocString . unLoc)

-- | What the source says about a field: word 13 of DATACONS.
sourceMark :: HsSrcBang -> Word32
sourceMark (HsSrcBang _ unpack strict) = 3 * u + s
  where
    u = case unpack of { NoSrcUnpack -> 0; SrcNoUnpack -> 1; SrcUnpack -> 2 }
    s = case strict of { NoSrcStrict -> 0; SrcLazy -> 1; SrcStrict -> 2 }

-- | Whether a family instance is in a module that declares neither the family nor any type in it.
isOrphanFamily :: FamInst -> Bool
#if MIN_VERSION_GLASGOW_HASKELL(9,8,0,0)
isOrphanFamily = isOrphan . fi_orphan
#else
isOrphanFamily i = null (filter here (fi_fam i : nameSetElemsStable (orphNamesOfTypes (fi_tys i))))
  where here n = nameModule_maybe n == nameModule_maybe (getName (fi_axiom i))
#endif
