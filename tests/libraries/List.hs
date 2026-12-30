-- | Prints what the packages in GHC's own database export; `modules.py` makes modules of it. The parts of a line stand between tabs, HOME is the module that defines the thing:
--
-- > package NAME VISIBLE                       "no" if a module needs `-package` to import from it
-- > module PACKAGE MODULE                      an exposed module
-- > values PACKAGE MODULE NAME HOME N ..       all values that it exports, and how many arguments each takes
-- > type PACKAGE MODULE NAME HOME              a type, class or family
-- > class PACKAGE MODULE NAME HOME KIND ..     the kinds of its parameters
-- > data PACKAGE MODULE NAME HOME N CON ..     a type of which every constructor is exported, and how many visible parameters it has. A constructor has its name, how many fields
-- >                                            it has and for each the type, as MODULE.NAME, or "-"
-- > record PACKAGE MODULE NAME HOME N CON ..   the same for a type with labels, which stand there instead of the types
-- > instance MODULES VARIABLES CONTEXT HEAD    an instance, if all that it names can be imported: from these modules (each as "PACKAGE" MODULE), whose names stand before the types
module Main (main) where

import Control.Monad (forM, forM_, unless, when)
import Control.Monad.IO.Class (liftIO)
import Data.List (intercalate, sortOn)
import qualified Data.Map as M
import Data.Maybe (fromMaybe)
import GHC
import GHC.Core.ConLike (ConLike (RealDataCon))
import GHC.Core.Class (className)
import GHC.Core.DataCon (dataConName, dataConOrigArgTys, dataConSourceArity)
import GHC.Core.InstEnv (instEnvElts)
import GHC.Core.Predicate (mkClassPred)
import GHC.Core.TyCo.FVs (tyConsOfType)
import GHC.Core.TyCo.Ppr (pprTheta, pprTyVars)
import GHC.Core.TyCo.Rep (Scaled (..))
import GHC.Core.TyCon (isAlgTyCon, isTupleTyCon, tyConVisibleTyVars)
import GHC.Core.Type (splitPiTy_maybe, splitTyConApp_maybe)
import GHC.Driver.Env (hscEPS, hsc_dflags, hsc_units)
import GHC.Driver.Session (initSDocContext)
import GHC.Tc.Utils.TcType (tcSplitDFunTy)
import GHC.Types.FieldLabel (flSelector)
import GHC.Types.Name (OccName, isBuiltInSyntax, isTyConName, isValName, nameModule_maybe, nameOccName, occNameString)
import GHC.Types.Unique.Set (nonDetEltsUniqSet)
import GHC.Types.Var (isVisiblePiTyBinder, tyVarKind)
import GHC.Unit.Info (mkUnit, unitExposedModules, unitIsExposed, unitPackageNameString)
import GHC.Unit.External (eps_inst_env)
import GHC.Unit.State (listUnitInfo)
import GHC.Utils.Outputable (Depth (..), NamePprCtx (..), QualifyName (..), mkUserStyle, ppr, showSDocOneLine, showSDocUnsafe)
import System.Environment (getArgs)

main :: IO ()
main = do
  [libdir] <- getArgs
  runGhc (Just libdir) $ do
    _ <- getSessionDynFlags >>= setSessionDynFlags
    units <- sortOn unitPackageNameString . listUnitInfo . hsc_units <$> getSession
    exported <- fmap concat $ forM units $ \u -> do
      say ["package", unitPackageNameString u, if unitIsExposed u then "yes" else "no"]
      fmap concat $ forM (sortOn (moduleNameString . fst) (unitExposedModules u)) $ \(name, from) -> do
        let place = [unitPackageNameString u, moduleNameString name]
        say ("module" : place)
        names <- maybe [] modInfoExports <$> getModuleInfo (fromMaybe (mkModule (mkUnit u) name) from)
        values <- forM (filter isValName names) $ \n -> do
          thing <- lookupName n
          pure [text n, home n, show (maybe 0 arguments thing)]
        unless (null values) $ say ("values" : place ++ concat values)
        forM_ (filter isTyConName names) $ \n -> do
          thing <- lookupName n
          let line what more = say (what : place ++ [text n, home n] ++ more)
          case thing of
            Just (ATyCon t) -> do
              line "type" []
              describe line (`M.member` M.fromList [(x, ()) | x <- names]) t
            _ -> pure ()
        pure [((home n, nameOccName n), (unitPackageNameString u, name)) | n <- names]
    env <- getSession
    known <- liftIO (hscEPS env)
    let places = M.fromListWithKey (\(from, _) new old -> if moduleNameString (snd new) == from then new else old) exported
        printed = showSDocOneLine (initSDocContext (hsc_dflags env) (mkUserStyle (naming places) AllTheWay))
    forM_ (instEnvElts (eps_inst_env known)) $ \i -> do
      let (vars, context, c, types) = tcSplitDFunTy (idType (instanceDFunId i))
          named = filter (not . isBuiltInSyntax) (className c : map getName (concatMap (nonDetEltsUniqSet . tyConsOfType) (context ++ types)))
      forM_ (mapM (\n -> M.lookup (home n, nameOccName n) places) named) $ \from ->
        say ["instance", intercalate "," (map show' (M.keys (M.fromList [(p, ()) | p <- from]))), printed (pprTyVars vars), printed (pprTheta context), printed (ppr (mkClassPred c types))]
 where
  say = liftIO . putStrLn . intercalate "\t"
  show' (package, name) = show package ++ " " ++ moduleNameString name

-- | Each name with the module that defines it, if that can be imported, else with the first one that exports it.
naming :: M.Map (String, OccName) (String, ModuleName) -> NamePprCtx
naming places = QueryQualify
  { queryQualifyName = \m name -> maybe NameNotInScope2 (NameQual . snd) (M.lookup (moduleNameString (moduleName m), name) places)
  , queryQualifyModule = const False
  , queryQualifyPackage = const False
  , queryPromotionTick = const True
  }

-- | The lines `class`, `data` and `record` of a type constructor.
describe :: Monad m => (String -> [String] -> m ()) -> (Name -> Bool) -> TyCon -> m ()
describe line exported t
  | Just c <- tyConClass_maybe t = line "class" [showSDocUnsafe (ppr (tyVarKind v)) | v <- parameters c]
  | isAlgTyCon t, not (null cons), all (exported . dataConName) cons = do
      line "data" (size : [unwords (start c ++ [typeName f | Scaled _ f <- dataConOrigArgTys c]) | c <- cons])
      when (any (not . null . dataConFieldLabels) cons) $ line "record" (size : [unwords (start c ++ map (text . flSelector) (dataConFieldLabels c)) | c <- cons])
  | otherwise = pure ()
 where
  cons = tyConDataCons t
  size = show (length (tyConVisibleTyVars t))
  start c = [text (dataConName c), show (dataConSourceArity c)]
  parameters :: Class -> [TyVar]
  parameters _ = tyConVisibleTyVars t

arguments :: TyThing -> Int
arguments thing = case thing of
  AnId v -> count (idType v)
  AConLike (RealDataCon c) -> dataConSourceArity c
  _ -> 0
 where
  count t = case splitPiTy_maybe t of
    Just (b, rest) -> (if isVisiblePiTyBinder b then 1 else 0) + count rest
    Nothing -> 0

typeName :: Type -> String
typeName f = case splitTyConApp_maybe f of
  Just (t, _) | isAlgTyCon t, not (isClassTyCon t), not (isTupleTyCon t) -> home (getName t) ++ "." ++ text (getName t)
  _ -> "-"

text, home :: Name -> String
text = occNameString . nameOccName
home = maybe "?" (moduleNameString . moduleName) . nameModule_maybe
