{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
-- | Writes the STG of a module as `fhc.exact.stg` declares it (src/exact/stg/stg.blood): `stg` is the final one, which `codeGen` gets,
-- `stg0` what CoreToStg made. `src/exact/stg/read.blood` reads both.
--
-- The work is done by @helper\/Program.hs@, with which fhc takes over from GHC when it builds packages. So tests with these dumps test that too.
module Stg (Program (..), tagInfo, writeStg, writeStg0) where

import Control.Monad (unless)

import GHC.Core.TyCon (TyCon)
import GHC.Stg.InferTags.TagSig (TagInfo (..))
import GHC.Stg.Syntax
import GHC.StgToCmm.Config
import GHC.Types.Var.Set (dVarSetElems)
import GHC.Unit.Module (Module)

import Out
import Program (newFiles, writeProgram)

-- | What `codeGen` gets.
data Program = Program { config :: StgToCmmConfig, declared :: [TyCon], tops :: [CgStgTopBinding] }

writeStg :: FilePath -> Module -> Program -> IO ()
writeStg path m p = do
  known (config p)
  files <- newFiles
  writeProgram files path "stg" m (config p) (declared p) dVarSetElems (tops p)

writeStg0 :: FilePath -> Module -> StgToCmmConfig -> [TyCon] -> [StgTopBinding] -> IO ()
writeStg0 path m c types program = do
  known c
  files <- newFiles
  writeProgram files path "stg0" m c types (const []) program

-- | Fails if there is an option that `fhc.exact.stg.Options` lacks.
known :: StgToCmmConfig -> IO ()
known c = unless (null unknown) (fail ("stages: the stage stg doesn't know " ++ unwords unknown))
  where
    unknown = [ name' | (name', on) <-
      [ ("-g", stgToCmmEmitDebugInfo), ("-ticky", stgToCmmDoTicky), ("-ticky-ap-thunk", stgToCmmTickyAP), ("-prof", stgToCmmSCCProfiling), ("-fhpc", stgToCmmOptHpc)
      , ("-finfo-table-map", stgToCmmInfoTableMap), ("-falignment-sanitisation", stgToCmmAlignCheck)
      , ("-dtag-inference-checks", stgToCmmDoTagCheck) ], on c ]

tagInfo :: Out -> TagInfo -> IO ()
tagInfo o = \case
  TagDunno -> con o "Dunno"
  TagTuple l -> con o "Tuple" >> list o (tagInfo o) l
  TagProper -> con o "Proper"
  TagTagged -> con o "Tagged"
