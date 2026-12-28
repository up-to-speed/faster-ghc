module SetupHooks (setupHooks) where

import Distribution.Simple.SetupHooks

-- | Gives every component a word at configure time, as the build type Hooks allows.
setupHooks :: SetupHooks
setupHooks = noSetupHooks { configureHooks = noConfigureHooks { preConfComponentHook = Just withWord } }

withWord :: PreConfComponentInputs -> IO PreConfComponentOutputs
withWord inputs = do
  let name = componentName (component inputs)
  putStrLn "SetupHooks adds a word"
  pure (noPreConfComponentOutputs inputs) { componentDiff = buildInfoComponentDiff name emptyBuildInfo { cppOptions = ["-DWORD=\"hooked\""] } }
