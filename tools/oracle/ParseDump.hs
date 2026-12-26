{-# LANGUAGE GHC2021, LambdaCase, OverloadedStrings, GADTs #-}
-- Oracle for fhc's parser: prints GHC's own syntax tree of each listed file as s-expressions,
-- in the text that `fhc.parsedump.main` prints for ours. See tools/oracle/parse.py.
--
--   ParseDump LIBDIR OUT LIST [spans]
--
-- Each line of LIST is a path and GHC flags for it, separated by tabs. The output has, per file,
-- a `FILE` line, then the module header, its imports and its declarations, one per line. A file
-- GHC can't parse gets one `ERROR line:col code message` line instead.
--
-- Where GHC's tree and ours hold the same thing in different shapes, both sides print one form:
-- operator chains are flat, prefix minus is `(neg e)`, sections have no parentheses around them,
-- and declarations that only GHC keeps (RULES, ANN, SPECIALISE instance, documentation) are left out.
module Main where

import Control.Exception (SomeException, try, evaluate)
import Control.Monad
import Control.Monad.IO.Class
import Data.ByteString qualified as BS
import Data.ByteString.Builder hiding (writeFile)
import Data.ByteString.Lazy qualified as BL
import Data.Char
import Data.IORef
import Data.List (sortOn, intersperse, stripPrefix)
import Data.List.NonEmpty (toList)
import Data.Maybe
import GHC hiding (parseModule)
import GHC.Data.Bag
import GHC.Data.FastString
import GHC.Data.Strict qualified as Strict
import GHC.Data.StringBuffer
import GHC.Driver.Config.Parser
import GHC.Driver.Env
import GHC.Driver.Errors.Types
import GHC.Driver.Session
import GHC.Parser (parseModule)
import GHC.Parser.Header (getOptions)
import GHC.Parser.Lexer (P (..), ParseResult (..), getPsErrorMessages, initParserState)
import GHC.SysTools.Cpp
import GHC.Types.Basic
import GHC.Types.Error
import GHC.Types.Fixity
import GHC.Types.ForeignCall
import GHC.Types.Name
import GHC.Types.Name.Reader
import GHC.Types.PkgQual
import GHC.Types.SourceText
import GHC.Types.SrcLoc
import GHC.Types.Var (Specificity (..))
import GHC.Unit.Module.Warnings
import GHC.Utils.Error
import GHC.Utils.Outputable (defaultSDocContext, empty, hang, ppr, renderWithContext, text, ($$))
import GHC.LanguageExtensions qualified as X
import Language.Haskell.Syntax.Basic (FieldLabelString (..), Role (..))
import System.Environment
import System.IO
import System.IO.Unsafe

main :: IO ()
main = do
  libdir : out : list : more <- getArgs
  writeIORef showSpans (more == ["spans"])
  entries <- map (splitOn '\t') . lines <$> readFile list
  h <- openBinaryFile out WriteMode
  hSetBuffering h (BlockBuffering (Just (1 << 20)))
  runGhc (Just libdir) $ do
    base <- getSessionDynFlags
    let hs2021 = lang_set base (Just GHC2021)
    -- Finds the package database, whose include directories the preprocessor needs.
    _ <- setSessionDynFlags hs2021
    forM_ entries $ \case
      [] -> pure ()
      f : flags -> do
        env <- getSession
        liftIO $ do
          hPutBuilder h ("FILE " <> str f <> "\n")
          r <- try (dumpFile env hs2021 (out ++ ".hspp") f flags >>= \b -> let t = toLazyByteString b in evaluate (BL.length t) >> pure t)
          case r of
            Right t -> BL.hPut h t
            Left (e :: SomeException) -> hPutBuilder h ("ERROR exception " <> str (concatMap oneLine (take 300 (show e))) <> "\n")
  hClose h
 where
  1 << n = 1 * 2 ^ (n :: Int)
  oneLine c = if c == '\n' then " | " else [c]

splitOn :: Char -> String -> [String]
splitOn c s = case break (== c) s of
  (a, []) -> [a | not (null a)]
  (a, _ : r) -> a : splitOn c r

{-# NOINLINE showSpans #-}
showSpans :: IORef Bool
showSpans = unsafePerformIO (newIORef False)

{-# NOINLINE withSpans #-}
withSpans :: Bool
withSpans = unsafePerformIO (readIORef showSpans)

-- `tmp` is where the preprocessor's output goes.
dumpFile :: HscEnv -> DynFlags -> FilePath -> FilePath -> [String] -> IO Builder
dumpFile env base tmp path flags = do
  let logger = hsc_logger env
  (df1, _, _) <- parseDynamicFlagsCmdLine base (map noLoc flags)
  buf0 <- hGetStringBuffer path
  let (_, opts0) = getOptions (initParserOpts df1) buf0 path
  (df2, _, _) <- parseDynamicFilePragma df1 opts0
  (df3, buf) <-
    if xopt X.Cpp df2
      then do
        doCpp logger (hsc_tmpfs env) df2 (hsc_unit_env env) (CppOpts {cppUseCc = False, cppLinePragmas = True}) path tmp
        buf1 <- hGetStringBuffer tmp
        let (_, opts1) = getOptions (initParserOpts df1) buf1 path
        (d, _, _) <- parseDynamicFilePragma df1 opts1
        pure (d, buf1)
      else pure (df2, buf0)
  let st = initParserState (initParserOpts df3) buf (mkRealSrcLoc (fsLit path) 1 1)
  pure $ case unP parseModule st of
    POk ps (L _ m)
      | e : _ <- errorsOf (getPsErrorMessages ps) -> errorLine e
      | otherwise -> module_ m
    PFailed ps -> case errorsOf (getPsErrorMessages ps) of
      e : _ -> errorLine e
      [] -> "ERROR none\n"
 where
  errorsOf = sortMsgBag Nothing . getMessages
  errorLine e =
    "ERROR " <> position (errMsgSpan e) <> " " <> maybe "0" (int . fromIntegral . diagnosticCodeNumber) (diagnosticCode (errMsgDiagnostic e)) <> " "
      <> str (unwords (words (renderWithContext defaultSDocContext (message (errMsgDiagnostic e))))) <> "\n"
  -- As in `GHC.Driver.Errors`.
  message d = formatBulleted (diagnosticMessage (defaultDiagnosticOpts @PsMessage) d) $$ case diagnosticHints d of
    [] -> empty
    [h] -> hang (text "Suggested fix:") 2 (ppr h)
    hs -> hang (text "Suggested fixes:") 2 (formatBulleted (mkDecorated (map ppr hs)))

-- Text

str :: String -> Builder
str = stringUtf8

node :: Builder -> [Builder] -> Builder
node tag xs = "(" <> tag <> foldMap (" " <>) xs <> ")"

group :: [Builder] -> Builder
group xs = "(" <> mconcat (intersperse " " xs) <> ")"

int :: Int -> Builder
int = intDec

position :: SrcSpan -> Builder
position = \case
  RealSrcSpan s _ -> int (srcSpanStartLine s) <> ":" <> int (srcSpanStartCol s)
  _ -> "?"

range :: SrcSpan -> Builder
range = \case
  RealSrcSpan s _ -> int (srcSpanStartLine s) <> ":" <> int (srcSpanStartCol s) <> "-" <> int (srcSpanEndLine s) <> ":" <> int (srcSpanEndCol s)
  _ -> "?"

-- With `spans`, every expression, pattern and type is followed by where it stands.
at :: SrcSpanAnn' a -> Builder -> Builder
at l b = if withSpans then b <> "@" <> range (locA l) else b

quoted :: String -> Builder
quoted s = "\"" <> foldMap ch s <> "\""

ch :: Char -> Builder
ch c
  | c >= ' ' && c < '\DEL' && c /= '"' && c /= '\\' = char7 c
  | otherwise = "\\" <> wordHex (fromIntegral (ord c)) <> ";"

none :: Builder
none = "~"

-- Names

rdr :: RdrName -> Builder
rdr = \case
  Unqual o -> occ o
  Qual m o -> str (moduleNameString m) <> "." <> occ o
  Orig _ o -> occ o
  Exact n
    | isTcOcc (nameOccName n) -> str (builtin (occNameString (nameOccName n)))
    | otherwise -> occ (nameOccName n)

occ :: OccName -> Builder
occ = str . occNameString

builtin :: String -> String
builtin s = case s of
  '(' : '%' : _ -> filter (/= '%') s -- the classes behind constraint tuples
  "Unit" -> "()"
  "List" -> "[]"
  "Unit#" -> "(##)"
  _ | Just r <- stripPrefix "Tuple" s, (n, e) <- span isDigit r, not (null n) ->
      let commas = replicate (read n - 1) ',' in if e == "#" then "(#" ++ commas ++ "#)" else "(" ++ commas ++ ")"
  _ -> s

lname :: GenLocated l RdrName -> Builder
lname (L _ n) = rdr n

placedName :: LocatedN RdrName -> Builder
placedName (L l n) = at l (rdr n)

names :: [GenLocated l RdrName] -> Builder
names = group . map lname

-- Modules

module_ :: HsModule GhcPs -> Builder
module_ m =
  "module " <> maybe "~" (str . moduleNameString . unLoc) (hsmodName m) <> "\n"
    <> maybe "exports ~\n" (\(L _ es) -> node "exports" (mapMaybe item es) <> "\n") (hsmodExports m)
    <> foldMap (\(L l i) -> range (locA l) <> " " <> import_ i <> "\n") (hsmodImports m)
    <> foldMap (\(l, b) -> range l <> " " <> b <> "\n") (concatMap decl (hsmodDecls m))

import_ :: ImportDecl GhcPs -> Builder
import_ i =
  node "import" $
    ["source" | ideclSource i == IsBoot]
      ++ ["qualified" | isImportDeclQualified (ideclQualified i)]
      ++ [quoted (unpackFS (sl_fs s)) | RawPkgQual s <- [ideclPkgQual i]]
      ++ [str (moduleNameString (unLoc (ideclName i)))]
      ++ [node "as" [str (moduleNameString n)] | Just (L _ n) <- [ideclAs i]]
      ++ [ node (case k of Exactly -> "only"; EverythingBut -> "hiding") (mapMaybe item es)
         | Just (k, L _ es) <- [ideclImportList i]
         ]

item :: LIE GhcPs -> Maybe Builder
item (L _ ie) = case ie of
  IEVar _ n -> Just (wrapped n)
  IEThingAbs _ n -> Just (wrapped n)
  IEThingAll _ n -> Just (node (wrapped n) [".."])
  IEThingWith _ n w ns -> Just (node (wrapped n) ([".." | IEWildcard _ <- [w]] ++ map sub ns))
  IEModuleContents _ (L _ m) -> Just (node "module" [str (moduleNameString m)])
  _ -> Nothing
 where
  wrapped (L _ w) = case w of
    IEName _ n | isRdrTc (unLoc n) || isRdrDataCon (unLoc n) -> node "type" [lname n]
               | otherwise -> lname n
    IEPattern _ n -> node "pattern" [lname n]
    IEType _ n -> node "type" [lname n]
  sub (L _ w) = case w of
    IEName _ n -> lname n
    IEPattern _ n -> lname n
    IEType _ n -> lname n

-- Declarations

type Placed = (SrcSpan, Builder)

decl :: LHsDecl GhcPs -> [Placed]
decl (L l d) = case d of
  TyClD _ t -> one (tycl t)
  InstD _ i -> one (inst i)
  DerivD _ i -> one (standalone i)
  ValD _ b -> [(locA l, bind b)]
  SigD _ s -> [(locA l, b) | Just b <- [sig s]]
  KindSigD _ (StandaloneKindSig _ n t) -> one (node "kindsig" [names [n], sigType t])
  DefD _ (DefaultDecl _ ts) -> one (node "default" (map type_ ts))
  ForD _ f -> one (foreign_ f)
  WarningD _ (Warnings _ ws) -> [(locA wl, node "deprecated" [names ns, warning t]) | L wl (Warning _ ns t) <- ws]
  SpliceD _ (SpliceDecl _ (L _ s) _) -> one (node "splice" [untyped s])
  RoleAnnotD _ (RoleAnnotDecl _ n rs) -> one (node "role" (lname n : map role rs))
  _ -> []
 where
  one b = [(locA l, b)]
  role (L _ r) = case r of
    Nothing -> "_"
    Just Nominal -> "nominal"
    Just Representational -> "representational"
    Just Phantom -> "phantom"

warning :: WarningTxt GhcPs -> Builder
warning t = quoted (joinLines [unpackFS (sl_fs (hsDocString s)) | L _ s <- ss])
 where
  ss = case t of
    WarningTxt _ _ x -> x
    DeprecatedTxt _ x -> x
  joinLines = foldr1' (\a b -> a ++ "\n" ++ b)
  foldr1' f xs = if null xs then "" else foldr1 f xs

-- Local declarations, or the body of a class or instance: back into source order.
inOrder :: [Placed] -> [Builder]
inOrder = map placed . sortOn (startOf . fst)
 where
  placed (l, b) = if withSpans then b <> "@" <> range l else b
  -- Not the line and column, which line markers can move backwards.
  startOf s = case s of
    RealSrcSpan _ (Strict.Just b) -> bufPos (bufSpanStart b)
    _ -> 0

tycl :: TyClDecl GhcPs -> Builder
tycl = \case
  FamDecl _ f -> family f
  SynDecl _ n vs _ t -> node "type" [lname n, qtvs vs, type_ t]
  DataDecl _ n vs _ d -> data_ [lname n, qtvs vs] d
  ClassDecl {tcdCtxt = c, tcdLName = n, tcdTyVars = vs, tcdFDs = fs, tcdSigs = ss, tcdMeths = ms, tcdATs = as, tcdATDefs = ds} ->
    node "class" $
      [context c, lname n, qtvs vs, group [names' x <> "->" <> names' y | L _ (FunDep _ x y) <- fs]]
        ++ inOrder
          ( [(locA l, b) | L l x <- ss, Just b <- [sig x]]
              ++ [(locA l, bind x) | L l x <- bagToList ms]
              ++ [(locA l, family x) | L l x <- as]
              ++ [(locA l, equation "default" (tfid_eqn x)) | L l x <- ds]
          )
 where
  names' = group . map lname

inst :: InstDecl GhcPs -> Builder
inst = \case
  TyFamInstD _ (TyFamInstDecl _ e) -> equation "" e
  DataFamInstD _ d -> dataInstance d
  ClsInstD _ ClsInstDecl {cid_poly_ty = t, cid_binds = bs, cid_sigs = ss, cid_tyfam_insts = ts, cid_datafam_insts = ds, cid_overlap_mode = o} ->
    node "instance" $
      [overlap o, sigType t]
        ++ inOrder
          ( [(locA l, b) | L l x <- ss, Just b <- [sig x]]
              ++ [(locA l, bind x) | L l x <- bagToList bs]
              ++ [(locA l, equation "" (tfid_eqn x)) | L l x <- ts]
              ++ [(locA l, dataInstance x) | L l x <- ds]
          )

overlap :: Maybe (LocatedP OverlapMode) -> Builder
overlap = \case
  Nothing -> none
  Just (L _ o) -> case o of
    NoOverlap _ -> none
    Overlappable _ -> "overlappable"
    Overlapping _ -> "overlapping"
    Overlaps _ -> "overlaps"
    Incoherent _ -> "incoherent"
    NonCanonical _ -> "noncanonical"

standalone :: DerivDecl GhcPs -> Builder
standalone (DerivDecl _ (HsWC _ t) s o) = node "standalone" (strategy s ++ [overlap o, sigType t])

strategy :: Maybe (LDerivStrategy GhcPs) -> [Builder]
strategy = \case
  Nothing -> [none, none]
  Just (L _ s) -> case s of
    StockStrategy _ -> ["stock", none]
    AnyclassStrategy _ -> ["anyclass", none]
    NewtypeStrategy _ -> ["newtype", none]
    ViaStrategy (XViaStrategyPs _ t) -> ["via", sigType t]

-- A family applied to arguments, as on the left of a type or data instance.
applied :: LIdP GhcPs -> HsTyPats GhcPs -> Builder
applied n as = group (placedName n : mapMaybe arg as)
 where
  arg = \case
    HsValArg t -> Just (type_ t)
    HsTypeArg _ k -> Just ("@" <> type_ k)
    HsArgPar _ -> Nothing

outer :: HsOuterFamEqnTyVarBndrs GhcPs -> Builder
outer = \case
  HsOuterImplicit _ -> group []
  HsOuterExplicit _ vs -> group (map (binder unflagged) vs)

equation :: Builder -> TyFamInstEqn GhcPs -> Builder
equation kind (FamEqn _ n vs ps _ t) = node ("equation" <> kind) [outer vs, applied n ps, type_ t]

dataInstance :: DataFamInstDecl GhcPs -> Builder
dataInstance (DataFamInstDecl (FamEqn _ n vs ps _ d)) = data_ ["instance", outer vs, applied n ps] d

family :: FamilyDecl GhcPs -> Builder
family (FamilyDecl _ info _ n vs _ (L _ r) inj) =
  node "family" $
    [kind, lname n, qtvs vs]
      ++ ( case r of
            NoSig _ -> [none, none]
            KindSig _ k -> [type_ k, none]
            TyVarSig _ b -> [none, binder unflagged b]
         )
      ++ [maybe none (\(L _ (InjectivityAnn _ a bs)) -> lname a <> "->" <> names bs) inj]
      ++ eqns
 where
  (kind, eqns) = case info of
    DataFamily -> ("data", [])
    OpenTypeFamily -> ("open", [])
    ClosedTypeFamily Nothing -> ("closed", [])
    ClosedTypeFamily (Just es) -> ("closed", [placed l (equation "" e) | L l e <- es])
  placed l b = if withSpans then b <> "@" <> range (locA l) else b

data_ :: [Builder] -> HsDataDefn GhcPs -> Builder
data_ front (HsDataDefn _ c _ k cons ds) =
  node kind (front ++ [context c, maybe none type_ k, group (map con cs), group (concatMap deriv ds)])
 where
  (kind, cs) = case cons of
    NewTypeCon x -> ("newtype", [x])
    DataTypeCons True xs -> ("typedata", xs)
    DataTypeCons False xs -> ("data", xs)
  deriv (L l (HsDerivingClause _ s (L _ ts))) =
    [at' l (node "deriving" (strategy s ++ case ts of DctSingle _ t -> [sigType t]; DctMulti _ xs -> map sigType xs))]
  at' l b = if withSpans then b <> "@" <> range (locA l) else b

con :: LConDecl GhcPs -> Builder
con (L l d) = place $ case d of
  ConDeclH98 _ n _ vs c as _ ->
    node "con" $
      [names [n], group (map (binder specificity) vs), context c] ++ case as of
        PrefixCon _ ts -> [group (map scaled ts), none]
        InfixCon a b -> [node "infix" [scaled a, scaled b], none]
        RecCon (L _ fs) -> [node "rec" (map field fs), none]
  ConDeclGADT _ ns _ (L _ vs) c as t _ ->
    node "con" $
      [ names (toList ns)
      , case vs of
          HsOuterImplicit _ -> group []
          HsOuterExplicit _ bs -> group (map (binder specificity) bs)
      , context c
      , case as of
          PrefixConGADT ts -> group (map scaled ts)
          RecConGADT (L _ fs) _ -> node "rec" (map field fs)
      , type_ t
      ]
 where
  place b = if withSpans then b <> "@" <> range (locA l) else b
  scaled (HsScaled _ t) = type_ t
  field (L _ (ConDeclField _ ns t _)) = node "field" [group [rdr (unLoc (foLabel n)) | L _ n <- ns], type_ t]

foreign_ :: ForeignDecl GhcPs -> Builder
foreign_ = \case
  ForeignImport _ n t (CImport (L _ src) (L _ c) (L _ s) _ _) ->
    node "foreign" ["import", conv c, safety s, entity src, lname n, sigType t]
  ForeignExport _ n t (CExport (L _ src) (L _ (CExportStatic _ _ c))) ->
    node "foreign" ["export", conv c, "safe", entity src, lname n, sigType t]
 where
  conv = \case
    CCallConv -> "ccall"
    CApiConv -> "capi"
    StdCallConv -> "stdcall"
    PrimCallConv -> "prim"
    JavaScriptCallConv -> "javascript"
  safety = \case
    PlaySafe -> "safe"
    PlayInterruptible -> "interruptible"
    PlayRisky -> "unsafe"
  entity = \case
    SourceText t -> str (unpackFS t)
    NoSourceText -> none

-- Bindings and signatures

bind :: HsBind GhcPs -> Builder
bind = \case
  FunBind _ n (MG _ (L _ ms))
    | [L _ (Match _ (FunRhs {mc_strictness = SrcStrict}) [] g)] <- ms -> node "pat" ("(! " <> lname n <> ")" : grhss g)
    | otherwise -> node "fun" (lname n : map match ms)
  PatBind _ p g -> node "pat" (pat p : grhss g)
  VarBind {} -> "varbind"
  PatSynBind _ (PSB _ n as p d) ->
    node "patsyn" $
      [lname n]
        ++ ( case as of
              PrefixCon _ xs -> ["prefix", names xs]
              InfixCon a b -> ["infix", names [a, b]]
              RecCon fs -> ["record", group [rdr (unLoc (foLabel (recordPatSynField f))) | f <- fs]]
           )
        ++ ( case d of
              Unidirectional -> ["<-", pat p]
              ImplicitBidirectional -> ["=", pat p]
              ExplicitBidirectional (MG _ (L _ ms)) -> ["where", pat p] ++ map match ms
           )

sig :: Sig GhcPs -> Maybe Builder
sig = \case
  TypeSig _ ns (HsWC _ t) -> Just (node "sig" [names ns, sigType t])
  PatSynSig _ ns t -> Just (node "patsig" [names ns, sigType t])
  ClassOpSig _ d ns t -> Just (node (if d then "defsig" else "sig") [names ns, sigType t])
  FixSig _ (FixitySig _ ns (Fixity _ p d)) -> Just (node (case d of InfixL -> "infixl"; InfixR -> "infixr"; InfixN -> "infix") [int (max 0 p), names ns]) -- `GHC.Types` gives `->` precedence -1
  MinimalSig _ _ -> Just (node "minimal" [])
  CompleteMatchSig _ (L _ ns) t -> Just (node "complete" [names ns, maybe none lname t])
  InlineSig _ n i -> Just (node "pragma" [str (renderWithContext defaultSDocContext (inlinePragmaName (inl_inline i))), lname n])
  SpecSig _ n _ _ -> Just (node "pragma" ["SPECIALISE", lname n])
  SCCFunSig _ n _ -> Just (node "pragma" ["SCC", lname n])
  _ -> Nothing

localBinds :: HsLocalBinds GhcPs -> [Builder]
localBinds = \case
  HsValBinds _ (ValBinds _ bs ss) -> inOrder ([(locA l, b) | L l x <- ss, Just b <- [sig x]] ++ [(locA l, bind x) | L l x <- bagToList bs])
  HsIPBinds _ (IPBinds _ bs) -> inOrder [(locA l, node "ipbind" [str (unpackFS (hsIPNameFS n)), expr e]) | L l (IPBind _ (L _ n) e) <- bs]
  _ -> []

match :: LMatch GhcPs (LHsExpr GhcPs) -> Builder
match (L l (Match _ c ps g)) = place (node tag (group (map pat ps) : grhss g))
 where
  tag = case c of
    FunRhs {mc_fixity = Infix} -> "imatch"
    _ -> "match"
  place b = if withSpans then b <> "@" <> range (locA l) else b

grhss :: GRHSs GhcPs (LHsExpr GhcPs) -> [Builder]
grhss (GRHSs _ gs bs) = map (\(L l g) -> alt (locA l) g) gs ++ [node "where" ds | let ds = localBinds bs, not (null ds)]

alt :: SrcSpan -> GRHS GhcPs (LHsExpr GhcPs) -> Builder
alt _ (GRHS _ gs e) = if null gs then expr e else node "alt" [group (map stmt gs), expr e]

-- Expressions

expr :: LHsExpr GhcPs -> Builder
expr (L _ (HsPragE _ _ x)) = expr x
expr (L l e) = at l $ case e of
  HsVar _ n -> lname n
  HsUnboundVar _ n -> rdr n
  HsOverLabel _ _ s -> node "label" [quoted (unpackFS s)]
  HsIPVar _ n -> node "ip" [str (unpackFS (hsIPNameFS n))]
  HsOverLit _ x
    -- `-1` as one literal, under `NegativeLiterals`: ours keeps the minus sign apart.
    | withSpans, Just y <- unsigned x -> node "neg" [overLit y <> "@" <> range (moved 1 (locA l))]
    | otherwise -> overLit x
  HsLit _ x -> lit x
  HsLam _ (MG _ (L _ ms)) -> node "lam" (map match ms)
  HsLamCase _ v (MG _ (L _ ms)) -> node (case v of LamCase -> "lamcase"; LamCases -> "lamcases") (map match ms)
  HsApp _ f x -> group [expr f, expr x]
  HsAppType _ f _ (HsWC _ t) -> node "@" [expr f, type_ t]
  OpApp {} -> node "infix" (operands (L l e))
  NegApp _ x _ -> node "neg" [expr x]
  HsPar _ _ (L _ (SectionL _ x o)) _ -> node "secl" (operands x ++ [expr o])
  HsPar _ _ (L _ (SectionR _ o x)) _ -> node "secr" (expr o : operands x)
  HsPar _ _ x _ -> node "par" [expr x]
  SectionL _ x o -> node "secl" (operands x ++ [expr o])
  SectionR _ o x -> node "secr" (expr o : operands x)
  ExplicitTuple _ as b -> node (boxity b) (map (\case Present _ x -> expr x; Missing _ -> none) as)
  ExplicitSum _ i n x -> node "sum" [int (i - 1), int n, expr x]
  HsCase _ x (MG _ (L _ ms)) -> node "case" (expr x : map match ms)
  HsIf _ c t f -> node "if" [expr c, expr t, expr f]
  HsMultiIf _ gs -> node "multiif" [alt (locA gl) g | L gl g <- gs]
  HsLet _ _ bs _ x -> node "let" [group (localBinds bs), expr x]
  HsDo _ f (L _ ss) -> case f of
    DoExpr m -> node ("do" <> maybe "" (\n -> "." <> str (moduleNameString n)) m) (map stmt ss)
    MDoExpr m -> node ("mdo" <> maybe "" (\n -> "." <> str (moduleNameString n)) m) (map stmt ss)
    _ -> comprehension ss
  ExplicitList _ xs -> node "list" (map expr xs)
  RecordCon _ (L _ n) (HsRecFields fs d) -> node "rec" (rdr n : map (fieldBind (rdr . unLoc . foLabel . unLoc) expr) fs ++ [".." | isJust d])
  RecordUpd _ x fs ->
    node "upd" $
      expr x : case fs of
        RegularRecUpdFields _ us -> map (fieldBind (ambiguous . unLoc) expr) us
        OverloadedRecUpdFields _ us -> map (fieldBind (path . unLoc) expr) us
  HsGetField _ x (L _ (DotFieldOcc _ (L _ (FieldLabelString f)))) -> node "get" [expr x, str (unpackFS f)]
  HsProjection _ fs -> node "proj" [str (unpackFS f) | L _ (DotFieldOcc _ (L _ (FieldLabelString f))) <- toList fs]
  ExprWithTySig _ x (HsWC _ t) -> node "sig" [expr x, sigType t]
  ArithSeq _ _ s ->
    node "range" $ case s of
      From a -> [expr a, none, none]
      FromThen a b -> [expr a, expr b, none]
      FromTo a c -> [expr a, none, expr c]
      FromThenTo a b c -> [expr a, expr b, expr c]
  HsTypedBracket _ x -> node "quote-texp" [expr x]
  HsUntypedBracket _ q -> case q of
    ExpBr _ x -> node "quote-exp" [expr x]
    PatBr _ p -> node "quote-pat" [pat p]
    DecBrL _ ds -> node "quote-decs" (map snd (concatMap decl ds))
    TypBr _ t -> node "quote-type" [type_ t]
    VarBr _ v n -> node (if v then "quote-name" else "quote-tyname") [lname n]
    _ -> "quote"
  HsTypedSplice _ x -> node "tsplice" [expr x]
  HsUntypedSplice _ s -> untypedNode s
  HsStatic _ x -> node "static" [expr x]
  HsProc {} -> "proc"
  _ -> "?"
 where
  unsigned x = case ol_val x of
    HsIntegral (IL t True v) -> Just x {ol_val = HsIntegral (IL t False v)}
    HsFractional f@FL {fl_neg = True} -> Just x {ol_val = HsFractional f {fl_neg = False}}
    _ -> Nothing
  ambiguous = \case
    Unambiguous _ n -> lname n
    Ambiguous _ n -> lname n
  path (FieldLabelStrings fs) = mconcat (intersperse "." [str (unpackFS f) | L _ (DotFieldOcc _ (L _ (FieldLabelString f))) <- fs])
  comprehension ss = case (last ss, init ss) of
    (L _ (LastStmt _ body _ _), qs) -> node "comp" $
      expr body : case qs of
        [L _ (ParStmt _ bs _ _)] -> [node "branch" (map stmt xs) | ParStmtBlock _ xs _ _ <- bs]
        _ -> [node "branch" (map stmt qs)]
    _ -> "?"

-- `a + b * c` as its operands and operators in order.
operands :: LHsExpr GhcPs -> [Builder]
operands x = case x of
  L _ (OpApp _ a o b) -> operands a ++ [expr o] ++ operands b
  _ -> [expr x]

boxity :: Boxity -> Builder
boxity = \case
  Boxed -> "tuple"
  Unboxed -> "utuple"

fieldBind :: (l -> Builder) -> (r -> Builder) -> LocatedAn n (HsFieldBind l r) -> Builder
fieldBind f g (L _ (HsFieldBind _ n x pun)) = if pun then node "field" [f n] else node "field" [f n, g x]

untyped :: HsUntypedSplice GhcPs -> Builder
untyped = \case
  HsUntypedSpliceExpr _ x -> expr x
  s -> untypedNode s

untypedNode :: HsUntypedSplice GhcPs -> Builder
untypedNode = \case
  HsUntypedSpliceExpr _ x -> node "splice" [expr x]
  HsQuasiQuote _ q (L _ t) -> node "quasi" [rdr q, quoted (unpackFS t)]

stmt :: LStmt GhcPs (LHsExpr GhcPs) -> Builder
stmt (L _ s) = case s of
  LastStmt _ e _ _ -> expr e
  BindStmt _ p e -> node "<-" [pat p, expr e]
  BodyStmt _ e _ _ -> expr e
  LetStmt _ bs -> node "let" (localBinds bs)
  RecStmt {recS_stmts = L _ ss} -> node "recstmt" (map stmt ss)
  ParStmt {} -> "parstmt"
  _ -> "transform"

-- Literals

overLit :: HsOverLit GhcPs -> Builder
overLit (OverLit _ v) = case v of
  HsIntegral i -> integral i
  HsFractional f -> fractional f
  HsIsString _ s -> quoted (unpackFS s)

integral :: IntegralLit -> Builder
integral (IL t neg v)
  | abs v < 2 ^ (64 :: Int) = signed (integerDec (abs v))
  | otherwise = signed (source t)
 where
  signed b = if neg then node "neg" [b] else b

-- The digits as written, without a sign.
source :: SourceText -> Builder
source = \case
  SourceText t -> str (dropWhile (== '-') (filter (/= '(') (unpackFS t)))
  NoSourceText -> "?"

fractional :: FractionalLit -> Builder
fractional (FL t neg _ _ _) = if neg then node "neg" [source t] else source t

lit :: HsLit GhcPs -> Builder
lit = \case
  HsChar _ c -> "'" <> ch c <> "'"
  HsCharPrim _ c -> "'" <> ch c <> "'#"
  HsString _ s -> quoted (unpackFS s)
  HsStringPrim _ b -> quoted (map (chr . fromIntegral) (BS.unpack b)) <> "#"
  HsInt _ i -> integral i
  HsIntPrim _ i -> integerDec i <> "#"
  HsWordPrim _ i -> integerDec i <> "##"
  HsFloatPrim _ f -> fractional f <> "#"
  HsDoublePrim _ f -> fractional f <> "##"
  _ -> "?"

-- Patterns

pat :: LPat GhcPs -> Builder
pat (L l p) = at l $ case p of
  WildPat _ -> "_"
  VarPat _ n -> lname n
  LazyPat _ q -> node "~" [pat q]
  AsPat _ n _ q -> node "as" [lname n, pat q]
  ParPat _ _ q _ -> node "par" [pat q]
  BangPat _ q -> node "!" [pat q]
  ListPat _ qs -> node "list" (map pat qs)
  TuplePat _ qs b -> node (boxity b) (map pat qs)
  SumPat _ q i n -> node "sum" [int (i - 1), int n, pat q]
  ConPat _ (L _ n) as -> case as of
    PrefixCon [] [] -> rdr n
    PrefixCon ts qs -> group (rdr n : ["@" <> type_ t | HsConPatTyArg _ (HsPS _ t) <- ts] ++ map pat qs)
    InfixCon _ _ -> node "infix" (patOperands (L l p))
    RecCon (HsRecFields fs d) -> node "rec" (rdr n : map (fieldBind (rdr . unLoc . foLabel . unLoc) pat) fs ++ [".." | isJust d])
  ViewPat _ e q -> node "view" [expr e, pat q]
  SplicePat _ s -> untypedNode s
  LitPat _ x -> lit x
  NPat _ (L _ x) neg _ -> maybe id (const (\b -> node "neg" [b])) neg (overLit x)
  SigPat _ q (HsPS _ t) -> node "sig" [pat q, type_ t]
  _ -> "?"

patOperands :: LPat GhcPs -> [Builder]
patOperands q = case q of
  L _ (ConPat _ (L _ n) (InfixCon a b)) -> patOperands a ++ [rdr n] ++ patOperands b
  _ -> [pat q]

-- Types

context :: Maybe (LHsContext GhcPs) -> Builder
context = \case
  Nothing -> group []
  Just (L _ ts) -> group (map type_ ts)

sigType :: LHsSigType GhcPs -> Builder
sigType (L l (HsSig _ vs t)) = case vs of
  HsOuterImplicit _ -> type_ t
  HsOuterExplicit _ bs -> at l (node "forall" [group (map (binder specificity) bs), type_ t])

type_ :: LHsType GhcPs -> Builder
type_ (L l t) = case t of
  HsDocTy _ x _ -> type_ x
  HsBangTy _ (HsSrcBang _ _ NoSrcStrict) x -> type_ x
  -- GHC's span starts at an `UNPACK` pragma. Ours starts at the mark, right before the type.
  HsBangTy _ (HsSrcBang _ (_ :: SrcUnpackedness) s) x | withSpans -> node (mark s) [type_ x] <> "@" <> range (moved (-1) (locA (getLoc x)))
  _ -> at l $ case t of
    HsForAllTy _ tele x -> case tele of
      HsForAllVis _ vs -> node "forall->" [group (map (binder unflagged) vs), type_ x]
      HsForAllInvis _ vs -> node "forall" [group (map (binder specificity) vs), type_ x]
    HsQualTy _ c x -> node "=>" [context (Just c), type_ x]
    HsTyVar _ p n -> tick p <> lname n
    HsAppTy _ f x -> group [type_ f, type_ x]
    HsAppKindTy _ f _ k -> node "@" [type_ f, type_ k]
    HsFunTy _ m a b -> case m of
      HsUnrestrictedArrow _ -> node "->" [type_ a, type_ b]
      HsLinearArrow _ -> node "%1->" [type_ a, type_ b]
      HsExplicitMult _ x _ -> node "%->" [type_ x, type_ a, type_ b]
    HsListTy _ x -> node "list" [type_ x]
    HsTupleTy _ s xs -> node (case s of HsUnboxedTuple -> "utuple"; _ -> "tuple") (map type_ xs)
    HsSumTy _ xs -> node "sum" (map type_ xs)
    HsOpTy {} -> node "infix" (typeOperands (L l t))
    -- GHC's parser puts parentheses of its own around an argument `*`.
    HsParTy _ (L ls (HsStarTy _ _)) | locA ls == locA l -> "*"
    HsParTy _ x -> node "par" [type_ x]
    HsIParamTy _ (L _ n) x -> node "ip" [str (unpackFS (hsIPNameFS n)), type_ x]
    HsStarTy _ _ -> "*"
    HsKindSig _ x k -> node "sig" [type_ x, type_ k]
    HsSpliceTy _ s -> untypedNode s
    HsBangTy _ (HsSrcBang _ _ s) x -> node (mark s) [type_ x]
    HsRecTy {} -> "record"
    HsExplicitListTy _ _ xs -> node "plist" (map type_ xs)
    HsExplicitTupleTy _ xs -> node "ptuple" (map type_ xs)
    HsTyLit _ x -> case x of
      HsNumTy _ n -> integerDec n
      HsStrTy _ s -> quoted (unpackFS s)
      HsCharTy _ c -> "'" <> ch c <> "'"
    HsWildCardTy _ -> "_"
    _ -> "?"

mark :: SrcStrictness -> Builder
mark = \case
  SrcLazy -> "~"
  _ -> "!"

-- The same span, starting some columns later.
moved :: Int -> SrcSpan -> SrcSpan
moved n = \case
  RealSrcSpan s b -> RealSrcSpan (mkRealSrcSpan (mkRealSrcLoc (srcSpanFile s) (srcSpanStartLine s) (srcSpanStartCol s + n)) (realSrcSpanEnd s)) b
  s -> s

tick :: PromotionFlag -> Builder
tick = \case
  IsPromoted -> "'"
  NotPromoted -> ""

typeOperands :: LHsType GhcPs -> [Builder]
typeOperands x = case x of
  L _ (HsOpTy _ p a n b) -> typeOperands a ++ [at (getLoc n) (tick p <> lname n)] ++ typeOperands b
  _ -> [type_ x]

qtvs :: LHsQTyVars GhcPs -> Builder
qtvs (HsQTvs _ vs) = group (map (binder visible) vs)
 where
  visible = \case
    HsBndrRequired -> ("", "", False)
    HsBndrInvisible _ -> ("@", "", False)

-- The marks around a binder, and whether it's in braces.
binder :: (flag -> (Builder, Builder, Bool)) -> LHsTyVarBndr flag GhcPs -> Builder
binder f (L _ b) = case b of
  UserTyVar _ fl n -> let (pre, _, br) = f fl in pre <> if br then "{" <> lname n <> "}" else lname n
  KindedTyVar _ fl n k ->
    let (pre, _, br) = f fl
        body = lname n <> " :: " <> type_ k
     in pre <> if br then "{" <> body <> "}" else "(" <> body <> ")"

specificity :: Specificity -> (Builder, Builder, Bool)
specificity = \case
  SpecifiedSpec -> ("", "", False)
  InferredSpec -> ("", "", True)

unflagged :: () -> (Builder, Builder, Bool)
unflagged () = ("", "", False)
