{-# LANGUAGE OverloadedStrings #-}
-- | A group of declarations that is type checked a first time as soon as it is renamed: the stages `solve` and `deriving` look into that.
module Group (Errors, trial, failed, environment) where

import Control.Monad

import GHC.Driver.Session
import GHC.Tc.Types hiding (Env)
import GHC.Tc.Types.Constraint (emptyWC)
import GHC.Tc.Errors.Types (TcRnMessage)
import GHC.Tc.Utils.Monad hiding (Env)
import GHC.Types.Basic (IntWithInf, intGtLimit)
import GHC.Types.Error (Messages, emptyMessages, errorsFound)
import GHC.Types.Name (nameOccName)
import GHC.Types.Name.Occurrence (isDataOcc, isFieldOcc)
import GHC.Types.Name.Reader (GlobalRdrElt, GlobalRdrEltX (..), Parent (..), globalRdrEnvElts, greName, greParent)
import GHC.Utils.Outputable (ppr, showSDocUnsafe)

import Core
import Out

type Errors = TcRef (Messages TcRnMessage)

-- | Checks something of a module in advance. What GHC counts and collects meanwhile doesn't reach the check that follows.
trial :: TcGblEnv -> (Errors -> TcM ()) -> TcM ()
trial outer check = void $ tryM $ do
  dfuns <- readTcRef (tcg_dfun_n outer) >>= newTcRef
  static <- newTcRef emptyWC
  errors <- newTcRef emptyMessages
  setErrsVar errors $ setGblEnv outer { tcg_dfun_n = dfuns, tcg_static_wc = static } $ check errors

-- | Whether GHC found an error.
failed :: Errors -> TcM Bool
failed errors = errorsFound <$> readTcRef errors

-- | What our type checker has to know about the module so far.
environment :: Env -> DynFlags -> TcGblEnv -> IO ()
environment e flags gbl = do
  w e "module" >> module_ (out e) (tcg_mod gbl)
  w e "\nexts" >> each e (n_ e . fromEnum) [ x | x <- [minBound .. maxBound], xopt x flags ]
  w e "\nlimits" >> mapM_ limit [reductionDepth flags, solverIterations flags] >> mapM_ (n_ e) [givensFuel flags, wantedsFuel flags, qcsFuel flags]
  w e "\ndefault" >> maybe (b_ e False) (\ts -> b_ e True >> each e (ty e) ts) (tcg_default gbl)
  w e "\nsafe" >> b_ e (safeLanguageOn flags)
  w e "\norphans" >> each e (module_ (out e)) (imp_orphs (tcg_imports gbl))
  w e "\nscope" >> each e gre (filter inScope (globalRdrEnvElts (tcg_rdr_env gbl)))
  w e "\ninsts" >> each e (instance_ e) (tcg_insts gbl)
  w e "\nfaminsts" >> each e (famInstance e) (tcg_fam_insts gbl)
  where
    limit :: IntWithInf -> IO ()
    limit x = n_ e (if intGtLimit maxBound x then read (showSDocUnsafe (ppr x)) else 0)
    gre g = nameOf e (greName g) >> case greParent g of
      ParentIs p -> nameOf e p
      NoParent -> n_ e 0

-- | What the solver asks for: constructors, to see through newtypes, and fields, for `HasField`. Derived code may use everything that the module defines.
inScope :: GlobalRdrElt -> Bool
inScope g = gre_lcl g || isDataOcc o || isFieldOcc o where o = nameOccName (greName g)
