{-# LANGUAGE CPP #-}
{-# LANGUAGE FlexibleInstances #-}
-- | Turns @.cabal@ files into a plain description of each component, using the Cabal library that
-- comes with the project's own GHC. fhc compiles this once per GHC and runs it whenever a
-- @.cabal@ file or the build plan changes.
--
-- Usage: @describe REQUEST@, where REQUEST holds one line per package:
--
-- > path/to/pkg.cabal TAB +flag -flag ... TAB tests|- TAB benchmarks|-
--
-- Prints one JSON object per package, one per line, with conditionals resolved and globs
-- expanded. A package that can't be described prints @{"cabal": PATH, "error": TEXT}@, and fhc
-- leaves the build to cabal.
module Main (main) where

import Control.Exception (SomeException, displayException, evaluate, try)
import Data.List (intercalate, isPrefixOf, nub)
import Data.Maybe (fromMaybe, maybeToList)
import System.Environment (getArgs)
import System.FilePath (takeDirectory)
import System.IO (hSetEncoding, stdout, utf8)
import System.Info (arch, fullCompilerVersion, os)

import Distribution.CabalSpecVersion (CabalSpecVersion (CabalSpecV2_0))
import Distribution.Compiler
import Distribution.Package
import Distribution.PackageDescription
import Distribution.PackageDescription.Configuration (finalizePD)
import Distribution.Pretty (Pretty, prettyShow)
import Distribution.Simple.Glob (matchDirFileGlob)
import Distribution.System
import Distribution.Types.ComponentRequestedSpec
#if MIN_VERSION_Cabal(3,15,0)
import Distribution.Types.DependencySatisfaction (DependencySatisfaction (..))
#endif
import Distribution.Utils.Path
import Distribution.Utils.ShortText (fromShortText)
import Distribution.Verbosity (silent)
import Language.Haskell.Extension (Language (Haskell98))
import Distribution.Version (mkVersion')
#if MIN_VERSION_Cabal(3,8,0)
import Distribution.Simple.PackageDescription (readGenericPackageDescription)
#else
import Distribution.PackageDescription.Parsec (readGenericPackageDescription)
#endif

-- ---------------------------------------------------------------------------------------------
-- Printing JSON

data J = S String | B Bool | A [J] | O [(String, J)]

render :: J -> String
render j = go j ""
  where
    go (S s) = showChar '"' . foldr ((.) . esc) id s . showChar '"'
    go (B b) = showString (if b then "true" else "false")
    go (A xs) = showChar '[' . sep (map go xs) . showChar ']'
    go (O fs) = showChar '{' . sep [go (S k) . showChar ':' . go v | (k, v) <- fs] . showChar '}'
    sep [] = id
    sep [x] = x
    sep (x : xs) = x . showChar ',' . sep xs
    esc '"' = showString "\\\""
    esc '\\' = showString "\\\\"
    esc c
      | c < ' ' = showString ("\\u00" ++ [digit (fromEnum c `div` 16), digit (fromEnum c `mod` 16)])
      | otherwise = showChar c
    digit n = "0123456789abcdef" !! n

strs :: [String] -> J
strs = A . map S

-- | Cabal turned most file paths into @SymbolicPath@s over time; this reads either kind.
class Path a where path :: a -> FilePath

instance Path [Char] where path = id

#if MIN_VERSION_Cabal(3,14,0)
instance Path (SymbolicPathX a from to) where path = getSymbolicPath
#else
instance Path (SymbolicPath from to) where path = getSymbolicPath
#endif

paths :: Path a => [a] -> J
paths = strs . map path

pretties :: Pretty a => [a] -> J
pretties = strs . map prettyShow

-- ---------------------------------------------------------------------------------------------
-- Packages

main :: IO ()
main = do
  [request] <- getArgs
  hSetEncoding stdout utf8
  text <- readFile request
  mapM_ one (lines text)

one :: String -> IO ()
one line = case splitTabs line of
  [cabal, flags, tests, benches] -> do
    r <- try (load cabal (words flags) (tests == "tests") (benches == "benchmarks") >>= evaluate . force)
    putStrLn $ case r of
      Right s -> s
      Left e -> render (O [("cabal", S cabal), ("error", S (displayException (e :: SomeException)))])
  _ -> pure ()
  where force j = let s = render j in length s `seq` s

splitTabs :: String -> [String]
splitTabs s = case break (== '\t') s of
  (a, _ : b) -> a : splitTabs b
  (a, []) -> [a]

load :: FilePath -> [String] -> Bool -> Bool -> IO J
load cabal flags tests benches = do
#if MIN_VERSION_Cabal(3,14,0)
  gpd <- readGenericPackageDescription silent Nothing (makeSymbolicPath cabal)
#else
  gpd <- readGenericPackageDescription silent cabal
#endif
  let assignment = mkFlagAssignment [(mkFlagName (drop 1 f), "+" `isPrefixOf` f) | f <- flags]
      requested = ComponentRequestedSpec {testsRequested = tests, benchmarksRequested = benches}
      compiler = unknownCompilerInfo (CompilerId GHC (mkVersion' fullCompilerVersion)) NoAbiTag
      platform = Platform (classifyArch Permissive arch) (classifyOS Permissive os)
#if MIN_VERSION_Cabal(3,15,0)
      any' = const Satisfied
#else
      any' = const True
#endif
  case finalizePD assignment requested any' platform compiler [] gpd of
    Left missing -> fail ("unresolved dependencies: " ++ intercalate ", " (map prettyShow missing))
    Right (pd, _) -> describe cabal pd

describe :: FilePath -> PackageDescription -> IO J
describe cabal pd = do
  let dir = takeDirectory cabal
      dataRoot = case path (dataDir pd) of "" -> "."; d -> d
  extra <- globs dir (map path (extraSrcFiles pd))
  datas <- globs (dir ++ "/" ++ dataRoot) (map path (dataFiles pd))
  pure $ O
    [ ("cabal", S cabal)
    , ("name", S (unPackageName (pkgName (package pd))))
    , ("version", S (prettyShow (pkgVersion (package pd))))
    , ("build_type", S (prettyShow (buildType pd)))
    , ("before_2", B (specVersion pd < CabalSpecV2_0))
    , ("data_dir", S dataRoot)
    , ("data_files", strs [if dataRoot == "." then f else dataRoot ++ "/" ++ f | f <- datas])
    , ("extra_files", strs extra)
    , ("synopsis", S (fromShortText (synopsis pd)))
    , ("copyright", S (fromShortText (copyright pd)))
    , ("homepage", S (fromShortText (homepage pd)))
    , ("components", A (concat
        [ map library' (maybeToList (library pd) ++ subLibraries pd)
        , map foreignLib (foreignLibs pd)
        , map executable (executables pd)
        , map testSuite (testSuites pd)
        , map benchmark (benchmarks pd)
        ]))
    ]
  where
    globs root = fmap (nub . concat) . mapM (glob root)
    -- A pattern that matches nothing is an error to Cabal's sdist, but not to a build.
    glob root pat = do
#if MIN_VERSION_Cabal(3,14,0)
      r <- try (matchDirFileGlob silent (specVersion pd) (Just (makeSymbolicPath root)) (makeSymbolicPath pat))
      pure (either (\e -> const [] (e :: SomeException)) (map getSymbolicPath) r)
#else
      r <- try (matchDirFileGlob silent (specVersion pd) root pat)
      pure (either (\e -> const [] (e :: SomeException)) id r)
#endif

-- ---------------------------------------------------------------------------------------------
-- Components, named the way plan.json names them

library' :: Library -> J
library' l = component name "library" (libBuildInfo l)
  [ ("exposed", pretties (exposedModules l))
  , ("reexported", pretties (reexportedModules l))
  , ("signatures", pretties (signatures l))
  ]
  where name = case libName l of
          LMainLibName -> "lib"
          LSubLibName n -> "lib:" ++ unUnqualComponentName n

foreignLib :: ForeignLib -> J
foreignLib f = component ("flib:" ++ unUnqualComponentName (foreignLibName f)) "foreign-library" (foreignLibBuildInfo f)
  [("unsupported", S "a foreign library")]

executable :: Executable -> J
executable e = component ("exe:" ++ unUnqualComponentName (exeName e)) "executable" (buildInfo e)
  [("main_is", S (path (modulePath e)))]

testSuite :: TestSuite -> J
testSuite t = component ("test:" ++ unUnqualComponentName (testName t)) "test-suite" (testBuildInfo t) $
  case testInterface t of
    TestSuiteExeV10 _ f -> [("main_is", S (path f))]
    TestSuiteLibV09 _ _ -> [("unsupported", S "a test suite of type detailed")]
    TestSuiteUnsupported _ -> [("unsupported", S "a test suite of an unknown type")]

benchmark :: Benchmark -> J
benchmark b = component ("bench:" ++ unUnqualComponentName (benchmarkName b)) "benchmark" (benchmarkBuildInfo b) $
  case benchmarkInterface b of
    BenchmarkExeV10 _ f -> [("main_is", S (path f))]
    BenchmarkUnsupported _ -> [("unsupported", S "a benchmark of an unknown type")]

component :: String -> String -> BuildInfo -> [(String, J)] -> J
component name kind bi rest = O $
  [ ("name", S name)
  , ("kind", S kind)
  , ("buildable", B (buildable bi))
  , ("source_dirs", case hsSourceDirs bi of [] -> strs ["."]; ds -> paths ds)
  , ("other_modules", pretties (otherModules bi))
  , ("autogen_modules", pretties (autogenModules bi))
  , ("virtual_modules", pretties (virtualModules bi))
  , ("language", S (prettyShow (fromMaybe defaultLang (defaultLanguage bi))))
  , ("extensions", pretties (nub (defaultExtensions bi ++ oldExtensions bi)))
  , ("ghc_options", strs (hcOptions GHC bi ++ hcSharedOptions GHC bi))
  , ("cpp_options", strs (cppOptions bi))
  , ("cc_options", strs (ccOptions bi))
  , ("cxx_options", strs (cxxOptions bi))
  , ("ld_options", strs (ldOptions bi))
  , ("hsc2hs_options", strs (hsc2hsOptions bi))
  , ("include_dirs", paths (includeDirs bi))
  , ("includes", paths (includes bi))
  , ("install_includes", paths (installIncludes bi))
  , ("c_sources", paths (cSources bi))
  , ("cxx_sources", paths (cxxSources bi))
  , ("asm_sources", paths (asmSources bi))
  , ("cmm_sources", paths (cmmSources bi))
  , ("extra_libs", strs (extraLibs bi))
  , ("extra_lib_dirs", paths (extraLibDirs bi))
  , ("frameworks", paths (frameworks bi))
  , ("framework_dirs", paths (extraFrameworkDirs bi))
  , ("pkgconfig", pretties (pkgconfigDepends bi))
  , ("mixins", pretties (mixins bi))
  , ("tools", strs (nub ([unUnqualComponentName e | ExeDependency _ e _ <- buildToolDepends bi]
                          ++ [n | LegacyExeDependency n _ <- buildTools bi])))
  ] ++ rest
  where defaultLang = Haskell98
