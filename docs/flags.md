# GHC's options: what fhc does with them

GHC 9.8.4 has 1,662 options; `ghc --show-options` lists them. They come from the command line, from `ghc-options` in a `.cabal` file, and from `OPTIONS_GHC` pragmas. fhc does one of two
things with each:

- **It follows the option itself** (1,321 options). The object files, interface files, messages and exit codes are those of GHC, byte for byte. 100 of them change nothing in what
  `ghc` writes, and each has a reason below.
- **It lets GHC compile the module** (250 options). The result is GHC's again, only later. 65 more need GHC only together with others, such as `-dsuppress-all`, which matters
  for dumps alone.

25 options are an error on their own, and GHC says so itself. With 1 the result is still another one than GHC's. No option is ignored silently: for each one there is a small module on which it matters, and both compilers get it, on
the command line and in a pragma. `FHC_GHC_WHY=1` prints the reason whenever our `ghc` command ([ghc.md](ghc.md)) leaves something to GHC, and `fhc build -v2` does the same.

<!-- written by tests/flags/page.py -->
| Options | All | fhc does the same | They change nothing | fhc or GHC | GHC | An error | Different |
|---|---|---|---|---|---|---|---|
| Language extensions | 305 | 297 | 2 |  | 4 | 2 |  |
| Warnings | 580 | 543 | 17 |  | 16 | 4 |  |
| How messages look | 92 | 44 | 6 | 4 | 38 |  |  |
| Files that come out | 49 | 30 | 2 | 2 | 13 | 2 |  |
| Packages | 29 | 11 | 6 | 1 | 5 | 6 |  |
| The preprocessor and other programs | 55 | 22 | 18 | 4 | 10 | 1 |  |
| Linking | 52 | 34 | 15 |  | 1 | 1 | 1 |
| Profiling, coverage and debugging | 43 | 9 |  | 14 | 20 |  |  |
| What goes on inside GHC | 165 | 3 | 4 | 37 | 121 |  |  |
| Several modules | 16 | 11 | 2 | 1 | 1 | 1 |  |
| GHCi, plugins and other code generators | 30 | 8 | 14 | 1 | 6 | 1 |  |
| Modes | 45 | 32 |  |  | 9 | 4 |  |
| Code and optimization | 201 | 177 | 14 | 1 | 6 | 3 |  |
| **All** | 1,662 | 1,221 | 100 | 65 | 250 | 25 | 1 |

## What packages use

The most common options, and all others that GHC has to follow and at least four packages of Stackage use:

| Packages | Option | Who follows it | Why GHC |
|---|---|---|---|
| 2,250 | `-Wall` | fhc |  |
| 928 | `-threaded` | fhc |  |
| 728 | `-rtsopts` | fhc |  |
| 630 | `-with-rtsopts=..` | fhc |  |
| 448 | `-F` | GHC | programs that make the text of a module: `fhc build` runs those that a module asks for, our `ghc` command doesn't yet |
| 446 | `-pgmF` | fhc or GHC | programs that make the text of a module: `fhc build` runs those that a module asks for, our `ghc` command doesn't yet |
| 428 | `-Wcompat` | fhc |  |
| 412 | `-O2` | fhc |  |
| 333 | `-Wincomplete-uni-patterns` | fhc |  |
| 305 | `-Wincomplete-record-updates` | fhc |  |
| 296 | `-Wredundant-constraints` | fhc |  |
| 220 | `-Wpartial-fields` | fhc |  |
| 43 | `-optF` | fhc or GHC | programs that make the text of a module: `fhc build` runs those that a module asks for, our `ghc` command doesn't yet |
| 30 | `-pgmL` | GHC | programs that make the text of a module: `fhc build` runs those that a module asks for, our `ghc` command doesn't yet |
| 26 | `-auto-all` | fhc or GHC | profiling |
| 19 | `-fdefer-type-errors` | GHC | errors that only happen when the program runs |
| 17 | `-dsuppress-all` | fhc or GHC | only for dumps |
| 17 | `-ddump-splices` | GHC | dumps: what GHC tells about its own work |
| 13 | `-ddump-simpl` | GHC | dumps: what GHC tells about its own work |
| 13 | `-caf-all` | fhc or GHC | profiling |
| 11 | `-fsimpl-tick-factor=..` | fhc or GHC | GHC stops when the simplifier has worked too long |
| 11 | `-ddump-to-file` | GHC | dumps: what GHC tells about its own work |
| 10 | `-fglasgow-exts` | GHC | messages in another form than the usual one |
| 9 | `-Wno-deferred-type-errors` | GHC | errors that only happen when the program runs |
| 9 | `-fllvm` | an error of GHC's | LLVM |
| 9 | `-fprof-auto-exported` | fhc or GHC | profiling |
| 9 | `-freverse-errors` | GHC | messages in another form than the usual one |
| 8 | `-fprint-potential-instances` | GHC | messages in another form than the usual one |
| 7 | `-fprint-explicit-kinds` | GHC | messages in another form than the usual one |
| 6 | `-dsuppress-idinfo` | fhc or GHC | only for dumps |
| 5 | `-dno-suppress-type-signatures` | fhc or GHC | only for dumps |
| 5 | `-fshow-warning-groups` | GHC | messages in another form than the usual one |
| 5 | `-prof` | GHC | profiling |
| 4 | `-dcore-lint` | GHC | checks of GHC's own work that print something |
| 4 | `-fconstraint-solver-iterations=..` | an error of GHC's |  |
| 4 | `-fprof-auto` | fhc or GHC | profiling |
| 4 | `-dsuppress-coercions` | fhc or GHC | only for dumps |
| 4 | `-dsuppress-module-prefixes` | fhc or GHC | only for dumps |
| 4 | `-dsuppress-uniques` | fhc or GHC | only for dumps |

## What GHC does

| Why | Options |
|---|---|
| programs that make the text of a module: `fhc build` runs those that a module asks for, our `ghc` command doesn't yet | `-F`, `-pgmL`, `-pgmF`, `-optL`, `-optF` |
| profiling | `-prof`, `-(no-)auto-all`, `-(no-)auto`, `-(no-)caf-all`, `-f(no-)prof-auto`, `-fprof-auto-top`, `-fprof-auto-exported`, `-fprof-auto-calls`, `-fprof-callers`, `-f(no-)prof-cafs`, `-f(no-)prof-count-entries`, `-f(no-)prof-late`, `-f(no-)prof-manual`, `-f(no-)prof-late-inline` |
| ticky-ticky profiling | `-ticky`, `-ticky-allocd`, `-ticky-LNE`, `-ticky-ap-thunk`, `-ticky-dyn-thunk`, `-ticky-tag-checks` |
| debug information | `-ddump-debug`, `-g` |
| coverage | `-hpcdir`, `-ddump-hpc`, `-ddump-ticked`, `-fhpc` |
| the table of closures for heap profiles | `-dipe-stats`, `-fdistinct-constructor-tables`, `-finfo-table-map` |
| errors that only happen when the program runs | `-fdefer-type-errors`, `-fdefer-typed-holes`, `-fdefer-out-of-scope-variables`, `-Wtyped-holes`, `-Wdeferred-type-errors`, `-Wdeferred-out-of-scope-variables`, `-Wno-typed-holes`, `-Wno-deferred-type-errors`, `-Wno-deferred-out-of-scope-variables`, `-Wwarn=typed-holes`, `-Wwarn=deferred-type-errors`, `-Wwarn=deferred-out-of-scope-variables`, `-Wno-error=typed-holes`, `-Wno-error=deferred-type-errors`, `-Wno-error=deferred-out-of-scope-variables` |
| messages in another form than the usual one | `-fmax-errors`, `-freverse-errors`, `-ddump-json`, `-dppr-debug`, `-fglasgow-exts`, `-fprint-explicit-foralls`, `-fprint-explicit-kinds`, `-fprint-explicit-coercions`, `-fprint-explicit-runtime-reps`, `-fprint-equality-relations`, `-f(no-)print-axiom-incomps`, `-fprint-unicode-syntax`, `-fprint-expanded-synonyms`, `-fprint-potential-instances`, `-fprint-redundant-promotion-ticks`, `-f(no-)print-typechecker-elaboration`, `-fshow-warning-groups`, `-fno-diagnostics-show-caret`, `-fno-helpful-errors`, `-fno-show-error-context` |
| the suggestions for a hole in another form than the usual one | `-f(no-)max-valid-hole-fits`, `-f(no-)max-refinement-hole-fits`, `-f(no-)refinement-level-hole-fits`, `-fsort-by-subsumption-hole-fits`, `-f(no-)abstract-refinement-hole-fits`, `-f(no-)show-hole-matches-of-hole-fits`, `-f(no-)show-type-app-vars-of-hole-fits`, `-fshow-docs-of-hole-fits`, `-f(no-)unclutter-valid-hole-fits`, `-fno-show-hole-constraints`, `-fno-show-valid-hole-fits`, `-fno-sort-valid-hole-fits`, `-fno-sort-by-size-hole-fits`, `-fno-show-provenance-of-hole-fits`, `-fno-show-type-of-hole-fits`, `-fno-show-type-app-of-hole-fits` |
| only for dumps | `-dumpdir`, `-ddump-file-prefix`, `-dhex-word-literals`, `-dsuppress-all`, `-dkeep-comments`, `-d(no-)debug-output`, `-d(no-)ppr-case-as-let`, `-d(no-)ppr-ticks`, `-d(no-)suppress-ticks`, `-d(no-)suppress-stg-free-vars`, `-d(no-)suppress-stg-exts`, `-d(no-)suppress-stg-reps`, `-d(no-)suppress-coercions`, `-d(no-)suppress-coercion-types`, `-d(no-)suppress-idinfo`, `-d(no-)suppress-unfoldings`, `-d(no-)suppress-module-prefixes`, `-d(no-)suppress-timestamps`, `-d(no-)suppress-type-applications`, `-d(no-)suppress-type-signatures`, `-d(no-)suppress-uniques`, `-d(no-)suppress-var-kinds`, `-d(no-)suppress-core-sizes`, `-f(no-)dump-with-ways` |
| dumps: what GHC tells about its own work | `-v`, `-Rghc-timing`, `-dstg-stats`, `-ddump-cmm`, `-ddump-cmm-from-stg`, `-ddump-cmm-raw`, `-ddump-cmm-verbose`, `-ddump-cmm-verbose-by-proc`, `-ddump-cmm-cfg`, `-ddump-cmm-cbe`, `-ddump-cmm-switch`, `-ddump-cmm-proc`, `-ddump-cmm-sp`, `-ddump-cmm-sink`, `-ddump-cmm-caf`, `-ddump-cmm-procmap`, `-ddump-cmm-split`, `-ddump-cmm-info`, `-ddump-cmm-cps`, `-ddump-cmm-opt`, `-ddump-cmm-thread-sanitizer`, `-ddump-cfg-weights`, `-ddump-core-stats`, `-ddump-asm`, `-ddump-js`, `-ddump-asm-native`, `-ddump-asm-liveness`, `-ddump-asm-regalloc`, `-ddump-asm-conflicts`, `-ddump-asm-regalloc-stages`, `-ddump-asm-stats`, `-ddump-llvm`, `-ddump-c-backend`, `-ddump-deriv`, `-ddump-ds`, `-ddump-ds-preopt`, `-ddump-foreign`, `-ddump-inlinings`, `-ddump-verbose-inlinings`, `-ddump-rule-firings`, `-ddump-rule-rewrites`, `-ddump-simpl-trace`, `-ddump-occur-anal`, `-ddump-parsed`, `-ddump-parsed-ast`, `-ddump-rn`, `-ddump-rn-ast`, `-ddump-simpl`, `-ddump-simpl-iterations`, `-ddump-spec`, `-ddump-spec-constr`, `-ddump-prep`, `-ddump-late-cc`, `-ddump-stg-from-core`, `-ddump-stg-unarised`, `-ddump-stg-final`, `-ddump-stg-cg`, `-ddump-stg`, `-ddump-stg-tags`, `-ddump-call-arity`, `-ddump-exitify`, `-ddump-stranal`, `-ddump-str-signatures`, `-ddump-cpranal`, `-ddump-cpr-signatures`, `-ddump-tc`, `-ddump-tc-ast`, `-ddump-hie`, `-ddump-types`, `-ddump-rules`, `-ddump-cse`, `-ddump-float-out`, `-ddump-full-laziness`, `-ddump-float-in`, `-ddump-liberate-case`, `-ddump-static-argument-transformation`, `-ddump-worker-wrapper`, `-ddump-rn-trace`, `-ddump-if-trace`, `-ddump-cs-trace`, `-ddump-tc-trace`, `-ddump-ec-trace`, `-ddump-splices`, `-dth-dec-file`, `-ddump-rn-stats`, `-ddump-opt-cmm`, `-ddump-simpl-stats`, `-ddump-bcos`, `-dsource-stats`, `-dverbose-core2core`, `-dverbose-stg2stg`, `-ddump-hi`, `-ddump-minimal-imports`, `-ddump-mod-cycles`, `-ddump-mod-map`, `-ddump-timings`, `-ddump-view-pattern-commoning`, `-ddump-to-file`, `-ddump-hi-diffs`, `-ddump-rtti`, `-dshow-passes`, `-dfaststring-stats`, `-ddump-faststrings`, `-drule-check`, `-dinline-check` |
| checks of GHC's own work that print something | `-dlint`, `-dcore-lint`, `-dlinear-core-lint`, `-dannot-lint` |
| GHC's internal numbers, on which the order of some names depends | `-dinitial-unique`, `-dunique-increment` |
| checks that go into the program, for bugs of GHC itself | `-dtag-inference-checks`, `-fcmm-thread-sanitizer` |
| files in between: fhc writes objects without them | `-tmpdir`, `-keep-hc-file`, `-keep-hc-files`, `-keep-hscpp-file`, `-keep-hscpp-files`, `-keep-s-file`, `-keep-s-files`, `-keep-tmp-files`, `-E`, `-S` |
| byte code, and interfaces without code | `-fno-code`, `-fbyte-code`, `-fobject-code`, `-fexternal-interpreter`, `-f(no-)write-interface`, `-fwrite-if-simplified-core`, `-f(no-)byte-code-and-object-code`, `-fbreak-points` |
| other ways to allocate registers | `-fregs-graph`, `-fregs-iterative` |
| plugins, which work on GHC's own data | `-plugin-package`, `-fplugin-trustworthy` |
| GHC's JavaScript backend | `-ddisable-js-minifier` |
| another layout rule, which nobody uses | `-Walternative-layout-rule-transitional`, `-Wno-alternative-layout-rule-transitional`, `-Wwarn=alternative-layout-rule-transitional`, `-Wno-error=alternative-layout-rule-transitional`, `-XAlternativeLayoutRule`, `-XAlternativeLayoutRuleTransitional` |
| trust in packages (Safe Haskell) | `-distrust-all-packages`, `-trust`, `-distrust`, `-fpackage-trust` |
| several packages in one run, and Backpack | `-working-dir` |
| a semaphore that several GHCs share | `-jsem` |
| other programs than those that GHC was built with | `-pgmc`, `-pgmc-supports-no-pie`, `-pgma`, `-pgml-supports-no-pie`, `-pgmar`, `-pgmotool`, `-pgminstall_name_tool`, `-pgmranlib` |
| another file with GHC's version for the C preprocessor | `-ghcversion-file` |
| rare ways of linking | `-staticlib` |
| GHC stops when the simplifier has worked too long | `-fsimpl-tick-factor` |
| only if the package isn't there | `-package-id` |
| other modes of `ghc` | `-?`, `--help`, `--show-packages`, `--show-iface`, `--run`, `--interactive`, `-e` |

## What changes nothing

Neither the files nor the messages of `ghc` look different with them:

| Why | Options |
|---|---|
| this is what GHC does anyway | `-rtsopts=some`, `-fclear-plugins`, `-fasm`, `-fno-break-points` |
| how fast GHC works, and with how much memory | `-j`, `-H` |
| how fast the type checker works | `-f(no-)family-application-cache` |
| how GHC hands long literals to the assembler: the bytes are the same | `-fbinary-blob-threshold` |
| nothing without a package database of the user's own, and the tests have none | `-(no-)user-package-db` |
| only for several packages in one run (`-unit`) | `-this-package-name`, `-hidden-module`, `-reexported-module` |
| only for plugins | `-hide-all-plugin-packages` |
| how the optimizer works: the tested modules come out the same, for GHC too | `-fstrictness-before`, `-ffloat-all-lams` |
| GHC checks its own work, and finds nothing | `-dstg-lint`, `-dcmm-lint`, `-dasm-lint`, `-f(no-)validate-ide-info` |
| only for GHCi and byte code | `-fhistory-size`, `-f(no-)ghci-history`, `-f(no-)ghci-leak-check`, `-f(no-)ghci-sandbox`, `-f(no-)unoptimized-core-for-interpreter`, `-f(no-)show-loaded-modules`, `-f(no-)prefer-byte-code` |
| only for Linux and Windows | `-rdynamic`, `-relative-dynlib-paths`, `-dynload` |
| macOS does it for every program | `-(no-)pie`, `-split-sections`, `-f(no-)split-sections` |
| only for Windows | `-pgmdll`, `-pgmwindres`, `-optwindres`, `-f(no-)embed-manifest`, `-f(no-)gen-manifest`, `-f(no-)shared-implib` |
| only for GHC's JavaScript backend | `-X(No)JavaScriptFFI` |
| only for LLVM (`-fllvm`) | `-pgmlo`, `-pgmlc`, `-pgmlm`, `-optlm`, `-optlo`, `-optlc`, `-dno-llvm-mangler` |
| only for an interpreter of its own (`-fexternal-interpreter`) | `-pgmi`, `-opti` |
| only for x86-64 | `-msse`, `-msse2`, `-msse3`, `-msse4`, `-mbmi`, `-mbmi2`, `-mfma`, `-fproc-alignment`, `-fblock-layout-weights`, `-fmax-inline-memcpy-insns`, `-fmax-inline-memset-insns`, `-f(no-)cmm-static-pred`, `-f(no-)expose-internal-symbols` |
| GHC 9.8.4 never gives this warning | `-Wsemigroup`, `-Wunsupported-llvm-version`, `-Wmissed-extra-shared-lib`, `-Wno-semigroup`, `-Wno-unsupported-llvm-version`, `-Wno-missed-extra-shared-lib`, `-Werror=semigroup`, `-Werror=unsupported-llvm-version`, `-Werror=missed-extra-shared-lib`, `-Wwarn=semigroup`, `-Wwarn=unsupported-llvm-version`, `-Wwarn=missed-extra-shared-lib`, `-Wno-error=semigroup`, `-Wno-error=unsupported-llvm-version`, `-Wno-error=missed-extra-shared-lib` |
| `-Werror=cpp-undef` makes no error of it either | `-Wwarn=cpp-undef`, `-Wno-error=cpp-undef` |
| GHC 9.8.4 counts these constraints with `-fgivens-expansion-fuel` | `-fqcs-expansion-fuel` |
| how GHC goes on after an error, which is the same if it compiles one module after the other | `-f(no-)defer-diagnostics`, `-f(no-)keep-going` |

## All options

Who follows an option on the command line, and who in a pragma. Many are errors in a pragma, such as those about packages.

### Language extensions

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-fglasgow-exts`, `-fpackage-trust`, `-XAlternativeLayoutRuleTransitional` | whether it is an error, messages | GHC | GHC |
| `-fno-glasgow-exts` | whether it is an error, messages | fhc | an error of GHC's |
| `-fno-safe-infer`, `-fno-safe-haskell`, `-X(No)ParallelArrays`, `-XRelaxedPolyRec`, `-XNoAlternativeLayoutRule`, `-XNoAutoDeriveTypeable`, `-XUnsafe`, `-XTrustworthy` | interface | fhc | fhc |
| `-f(no-)th`, `-f(no-)fi`, `-f(no-)ffi`, `-f(no-)arrows`, `-f(no-)implicit-prelude`, `-f(no-)bang-patterns`, `-f(no-)monomorphism-restriction`, `-f(no-)extended-default-rules`, `-f(no-)implicit-params`, `-f(no-)scoped-type-variables`, `-f(no-)allow-undecidable-instances`, `-f(no-)allow-incoherent-instances`, `-X(No)AllowAmbiguousTypes`, `-X(No)Arrows`, `-X(No)BangPatterns`, `-X(No)BinaryLiterals`, `-X(No)CApiFFI`, `-X(No)CPP`, `-X(No)CUSKs`, `-X(No)ConstrainedClassMethods`, `-X(No)ConstraintKinds`, `-X(No)DataKinds`, `-X(No)DatatypeContexts`, `-X(No)DefaultSignatures`, `-X(No)DeriveAnyClass`, `-X(No)DeriveDataTypeable`, `-X(No)DeriveFoldable`, `-X(No)DeriveFunctor`, `-X(No)DeriveGeneric`, `-X(No)DeriveLift`, `-X(No)DeriveTraversable`, `-X(No)DerivingStrategies`, `-X(No)DerivingVia`, `-X(No)DisambiguateRecordFields`, `-X(No)DoAndIfThenElse`, `-X(No)BlockArguments`, `-X(No)DoRec`, `-X(No)DuplicateRecordFields`, `-X(No)FieldSelectors`, `-X(No)EmptyCase`, `-X(No)EmptyDataDecls`, `-X(No)EmptyDataDeriving`, `-X(No)ExistentialQuantification`, `-X(No)ExplicitForAll`, `-X(No)ExplicitNamespaces`, `-X(No)ExtendedDefaultRules`, `-X(No)ExtendedLiterals`, `-X(No)FlexibleContexts`, `-X(No)FlexibleInstances`, `-X(No)ForeignFunctionInterface`, `-X(No)FunctionalDependencies`, `-X(No)GADTSyntax`, `-X(No)GADTs`, `-X(No)GHCForeignImportPrim`, `-X(No)GeneralizedNewtypeDeriving`, `-X(No)GeneralisedNewtypeDeriving`, `-X(No)ImplicitParams`, `-X(No)ImplicitPrelude`, `-X(No)ImportQualifiedPost`, `-X(No)ImpredicativeTypes`, `-X(No)IncoherentInstances`, `-X(No)TypeFamilyDependencies`, `-X(No)InstanceSigs`, `-X(No)ApplicativeDo`, `-X(No)InterruptibleFFI`, `-X(No)KindSignatures`, `-X(No)LambdaCase`, `-X(No)LiberalTypeSynonyms`, `-X(No)LinearTypes`, `-X(No)MagicHash`, `-X(No)MonadComprehensions`, `-X(No)MonoLocalBinds`, `-X(No)DeepSubsumption`, `-X(No)MonomorphismRestriction`, `-X(No)MultiParamTypeClasses`, `-X(No)MultiWayIf`, `-X(No)NumericUnderscores`, `-X(No)NPlusKPatterns`, `-X(No)NamedFieldPuns`, `-X(No)NamedWildCards`, `-X(No)NegativeLiterals`, `-X(No)HexFloatLiterals`, `-XNondecreasingIndentation`, `-X(No)NullaryTypeClasses`, `-X(No)NumDecimals`, `-X(No)OverloadedLabels`, `-X(No)OverloadedLists`, `-X(No)OverloadedStrings`, `-X(No)PackageImports`, `-X(No)ParallelListComp`, `-X(No)PartialTypeSignatures`, `-X(No)PatternSignatures`, `-X(No)PatternSynonyms`, `-X(No)PolyKinds`, `-X(No)PolymorphicComponents`, `-X(No)QuantifiedConstraints`, `-X(No)PostfixOperators`, `-X(No)QuasiQuotes`, `-X(No)QualifiedDo`, `-X(No)Rank2Types`, `-X(No)RankNTypes`, `-X(No)RebindableSyntax`, `-X(No)OverloadedRecordDot`, `-X(No)RecordPuns`, `-X(No)RecordWildCards`, `-X(No)RecursiveDo`, `-X(No)RelaxedLayout`, `-X(No)RoleAnnotations`, `-X(No)ScopedTypeVariables`, `-X(No)StandaloneDeriving`, `-X(No)StarIsType`, `-X(No)StaticPointers`, `-X(No)StrictData`, `-X(No)TemplateHaskell`, `-X(No)TemplateHaskellQuotes`, `-X(No)StandaloneKindSignatures`, `-X(No)TraditionalRecordSyntax`, `-X(No)TransformListComp`, `-X(No)TupleSections`, `-X(No)TypeAbstractions`, `-X(No)TypeApplications`, `-X(No)TypeData`, `-XTypeInType`, `-X(No)TypeFamilies`, `-X(No)TypeOperators`, `-X(No)TypeSynonymInstances`, `-X(No)UnboxedTuples`, `-X(No)UnboxedSums`, `-X(No)UndecidableInstances`, `-X(No)UndecidableSuperClasses`, `-X(No)UnicodeSyntax`, `-X(No)UnliftedDatatypes`, `-X(No)UnliftedFFITypes`, `-X(No)UnliftedNewtypes`, `-X(No)ViewPatterns`, `-XNoNondecreasingIndentation`, `-XNoOverloadedRecordUpdate`, `-XSafe` | whether it is an error, messages | fhc | fhc |
| `-f(no-)allow-overlapping-instances`, `-X(No)LexicalNegation`, `-X(No)OverlappingInstances`, `-XHaskell98`, `-XHaskell2010`, `-XGHC2021` | messages | fhc | fhc |
| `-XAlternativeLayoutRule` | interface | GHC | GHC |
| `-XAutoDeriveTypeable`, `-X(No)PatternGuards`, `-XNoRelaxedPolyRec`, `-XNoTypeInType` | messages, interface | fhc | fhc |
| `-X(No)JavaScriptFFI` | nothing | fhc | fhc |
| `-XOverloadedRecordUpdate`, `-XNoAlternativeLayoutRuleTransitional` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-X(No)Strict` | interface, code | fhc | fhc |

### Warnings

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-W`, `-w`, `-Wdefault`, `-Wextra`, `-Wall`, `-Weverything`, `-Wno-default`, `-Wno-extra`, `-Wno-all`, `-Wno-everything`, `-Wincomplete-patterns`, `-Wincomplete-uni-patterns`, `-Wincomplete-record-updates`, `-Wunused-imports`, `-Wsimplifiable-class-constraints`, `-Wno-incomplete-patterns`, `-Wno-incomplete-uni-patterns`, `-Wno-incomplete-record-updates`, `-Wno-unused-imports`, `-Wno-simplifiable-class-constraints` | messages, code | fhc | fhc |
| `-Werror`, `-Wwarn`, `-Werror=compat`, `-Werror=unused-binds`, `-Werror=extended-warnings`, `-Werror=default`, `-Werror=extra`, `-Werror=all`, `-Werror=everything`, `-Wwarn=compat`, `-Wwarn=unused-binds`, `-Wwarn=extended-warnings`, `-Wwarn=default`, `-Wwarn=extra`, `-Wwarn=all`, `-Wwarn=everything`, `-Wno-error=compat`, `-Wno-error=unused-binds`, `-Wno-error=extended-warnings`, `-Wno-error=default`, `-Wno-error=extra`, `-Wno-error=all`, `-Wno-error=everything`, `-Werror=duplicate-exports`, `-Werror=redundant-constraints`, `-Werror=implicit-prelude`, `-Werror=incomplete-patterns`, `-Werror=incomplete-uni-patterns`, `-Werror=incomplete-record-updates`, `-Werror=overflowed-literals`, `-Werror=empty-enumerations`, `-Werror=missing-fields`, `-Werror=missing-import-lists`, `-Werror=missing-methods`, `-Werror=missing-signatures`, `-Werror=missing-local-signatures`, `-Werror=name-shadowing`, `-Werror=overlapping-patterns`, `-Werror=type-defaults`, `-Werror=monomorphism-restriction`, `-Werror=unused-top-binds`, `-Werror=unused-local-binds`, `-Werror=unused-pattern-binds`, `-Werror=unused-imports`, `-Werror=unused-matches`, `-Werror=unused-type-patterns`, `-Werror=unused-foralls`, `-Werror=unused-record-wildcards`, `-Werror=redundant-bang-patterns`, `-Werror=redundant-record-wildcards`, `-Werror=deprecated-flags`, `-Werror=dodgy-exports`, `-Werror=dodgy-imports`, `-Werror=orphans`, `-Werror=identities`, `-Werror=tabs`, `-Werror=unrecognised-pragmas`, `-Werror=misplaced-pragmas`, `-Werror=dodgy-foreign-imports`, `-Werror=unused-do-bind`, `-Werror=wrong-do-bind`, `-Werror=unsafe`, `-Werror=safe`, `-Werror=trustworthy-safe`, `-Werror=unsupported-calling-conventions`, `-Werror=inline-rule-shadowing`, `-Werror=partial-type-signatures`, `-Werror=missing-exported-signatures`, `-Werror=unticked-promoted-constructors`, `-Werror=deriving-typeable`, `-Werror=noncanonical-monad-instances`, `-Werror=noncanonical-monoid-instances`, `-Werror=missing-pattern-synonym-signatures`, `-Werror=unrecognised-warning-flags`, `-Werror=simplifiable-class-constraints`, `-Werror=unbanged-strict-patterns`, `-Werror=missing-home-modules`, `-Werror=partial-fields`, `-Werror=missing-export-lists`, `-Werror=inaccessible-code`, `-Werror=star-is-type`, `-Werror=star-binder`, `-Werror=missing-deriving-strategies`, `-Werror=prepositive-qualified-module`, `-Werror=unused-packages`, `-Werror=inferred-safe-imports`, `-Werror=missing-safe-haskell-mode`, `-Werror=compat-unqualified-imports`, `-Werror=deriving-defaults`, `-Werror=invalid-haddock`, `-Werror=operator-whitespace-ext-conflict`, `-Werror=operator-whitespace`, `-Werror=ambiguous-fields`, `-Werror=implicit-lift`, `-Werror=missing-kind-signatures`, `-Werror=missing-poly-kind-signatures`, `-Werror=missing-exported-pattern-synonym-signatures`, `-Werror=redundant-strictness-flags`, `-Werror=forall-identifier`, `-Werror=unicode-bidirectional-format-characters`, `-Werror=gadt-mono-local-binds`, `-Werror=type-equality-out-of-scope`, `-Werror=type-equality-requires-operators`, `-Werror=loopy-superclass-solve`, `-Werror=term-variable-capture`, `-Werror=missing-role-annotations`, `-Werror=implicit-rhs-quantification`, `-Werror=incomplete-export-warnings`, `-Werror=inconsistent-flags`, `-Wwarn=duplicate-exports`, `-Wwarn=redundant-constraints`, `-Wwarn=implicit-prelude`, `-Wwarn=incomplete-patterns`, `-Wwarn=incomplete-uni-patterns`, `-Wwarn=incomplete-record-updates`, `-Wwarn=overflowed-literals`, `-Wwarn=empty-enumerations`, `-Wwarn=missing-fields`, `-Wwarn=missing-import-lists`, `-Wwarn=missing-methods`, `-Wwarn=missing-signatures`, `-Wwarn=missing-local-signatures`, `-Wwarn=name-shadowing`, `-Wwarn=overlapping-patterns`, `-Wwarn=type-defaults`, `-Wwarn=monomorphism-restriction`, `-Wwarn=unused-top-binds`, `-Wwarn=unused-local-binds`, `-Wwarn=unused-pattern-binds`, `-Wwarn=unused-imports`, `-Wwarn=unused-matches`, `-Wwarn=unused-type-patterns`, `-Wwarn=unused-foralls`, `-Wwarn=unused-record-wildcards`, `-Wwarn=redundant-bang-patterns`, `-Wwarn=redundant-record-wildcards`, `-Wwarn=deprecated-flags`, `-Wwarn=dodgy-exports`, `-Wwarn=dodgy-imports`, `-Wwarn=orphans`, `-Wwarn=identities`, `-Wwarn=tabs`, `-Wwarn=unrecognised-pragmas`, `-Wwarn=misplaced-pragmas`, `-Wwarn=dodgy-foreign-imports`, `-Wwarn=unused-do-bind`, `-Wwarn=wrong-do-bind`, `-Wwarn=unsafe`, `-Wwarn=safe`, `-Wwarn=trustworthy-safe`, `-Wwarn=unsupported-calling-conventions`, `-Wwarn=inline-rule-shadowing`, `-Wwarn=partial-type-signatures`, `-Wwarn=missing-exported-signatures`, `-Wwarn=unticked-promoted-constructors`, `-Wwarn=deriving-typeable`, `-Wwarn=noncanonical-monad-instances`, `-Wwarn=noncanonical-monoid-instances`, `-Wwarn=missing-pattern-synonym-signatures`, `-Wwarn=unrecognised-warning-flags`, `-Wwarn=simplifiable-class-constraints`, `-Wwarn=unbanged-strict-patterns`, `-Wwarn=missing-home-modules`, `-Wwarn=partial-fields`, `-Wwarn=missing-export-lists`, `-Wwarn=inaccessible-code`, `-Wwarn=star-is-type`, `-Wwarn=star-binder`, `-Wwarn=missing-deriving-strategies`, `-Wwarn=prepositive-qualified-module`, `-Wwarn=unused-packages`, `-Wwarn=inferred-safe-imports`, `-Wwarn=missing-safe-haskell-mode`, `-Wwarn=compat-unqualified-imports`, `-Wwarn=deriving-defaults`, `-Wwarn=invalid-haddock`, `-Wwarn=operator-whitespace-ext-conflict`, `-Wwarn=operator-whitespace`, `-Wwarn=ambiguous-fields`, `-Wwarn=implicit-lift`, `-Wwarn=missing-kind-signatures`, `-Wwarn=missing-poly-kind-signatures`, `-Wwarn=missing-exported-pattern-synonym-signatures`, `-Wwarn=redundant-strictness-flags`, `-Wwarn=forall-identifier`, `-Wwarn=unicode-bidirectional-format-characters`, `-Wwarn=gadt-mono-local-binds`, `-Wwarn=type-equality-out-of-scope`, `-Wwarn=type-equality-requires-operators`, `-Wwarn=loopy-superclass-solve`, `-Wwarn=term-variable-capture`, `-Wwarn=missing-role-annotations`, `-Wwarn=implicit-rhs-quantification`, `-Wwarn=incomplete-export-warnings`, `-Wwarn=inconsistent-flags`, `-Wno-error=duplicate-exports`, `-Wno-error=redundant-constraints`, `-Wno-error=implicit-prelude`, `-Wno-error=incomplete-patterns`, `-Wno-error=incomplete-uni-patterns`, `-Wno-error=incomplete-record-updates`, `-Wno-error=overflowed-literals`, `-Wno-error=empty-enumerations`, `-Wno-error=missing-fields`, `-Wno-error=missing-import-lists`, `-Wno-error=missing-methods`, `-Wno-error=missing-signatures`, `-Wno-error=missing-local-signatures`, `-Wno-error=name-shadowing`, `-Wno-error=overlapping-patterns`, `-Wno-error=type-defaults`, `-Wno-error=monomorphism-restriction`, `-Wno-error=unused-top-binds`, `-Wno-error=unused-local-binds`, `-Wno-error=unused-pattern-binds`, `-Wno-error=unused-imports`, `-Wno-error=unused-matches`, `-Wno-error=unused-type-patterns`, `-Wno-error=unused-foralls`, `-Wno-error=unused-record-wildcards`, `-Wno-error=redundant-bang-patterns`, `-Wno-error=redundant-record-wildcards`, `-Wno-error=deprecated-flags`, `-Wno-error=dodgy-exports`, `-Wno-error=dodgy-imports`, `-Wno-error=orphans`, `-Wno-error=identities`, `-Wno-error=tabs`, `-Wno-error=unrecognised-pragmas`, `-Wno-error=misplaced-pragmas`, `-Wno-error=dodgy-foreign-imports`, `-Wno-error=unused-do-bind`, `-Wno-error=wrong-do-bind`, `-Wno-error=unsafe`, `-Wno-error=safe`, `-Wno-error=trustworthy-safe`, `-Wno-error=unsupported-calling-conventions`, `-Wno-error=inline-rule-shadowing`, `-Wno-error=partial-type-signatures`, `-Wno-error=missing-exported-signatures`, `-Wno-error=unticked-promoted-constructors`, `-Wno-error=deriving-typeable`, `-Wno-error=noncanonical-monad-instances`, `-Wno-error=noncanonical-monoid-instances`, `-Wno-error=missing-pattern-synonym-signatures`, `-Wno-error=unrecognised-warning-flags`, `-Wno-error=simplifiable-class-constraints`, `-Wno-error=unbanged-strict-patterns`, `-Wno-error=missing-home-modules`, `-Wno-error=partial-fields`, `-Wno-error=missing-export-lists`, `-Wno-error=inaccessible-code`, `-Wno-error=star-is-type`, `-Wno-error=star-binder`, `-Wno-error=missing-deriving-strategies`, `-Wno-error=prepositive-qualified-module`, `-Wno-error=unused-packages`, `-Wno-error=inferred-safe-imports`, `-Wno-error=missing-safe-haskell-mode`, `-Wno-error=compat-unqualified-imports`, `-Wno-error=deriving-defaults`, `-Wno-error=invalid-haddock`, `-Wno-error=operator-whitespace-ext-conflict`, `-Wno-error=operator-whitespace`, `-Wno-error=ambiguous-fields`, `-Wno-error=implicit-lift`, `-Wno-error=missing-kind-signatures`, `-Wno-error=missing-poly-kind-signatures`, `-Wno-error=missing-exported-pattern-synonym-signatures`, `-Wno-error=redundant-strictness-flags`, `-Wno-error=forall-identifier`, `-Wno-error=unicode-bidirectional-format-characters`, `-Wno-error=gadt-mono-local-binds`, `-Wno-error=type-equality-out-of-scope`, `-Wno-error=type-equality-requires-operators`, `-Wno-error=loopy-superclass-solve`, `-Wno-error=term-variable-capture`, `-Wno-error=missing-role-annotations`, `-Wno-error=implicit-rhs-quantification`, `-Wno-error=incomplete-export-warnings`, `-Wno-error=inconsistent-flags`, `-Werror=warnings-deprecations`, `-Wwarn=warnings-deprecations`, `-Wno-error=warnings-deprecations` | whether it is an error, messages | fhc | fhc |
| `-Wnot` | code | fhc | fhc |
| `-Wcompat`, `-Wunused-binds`, `-Wextended-warnings`, `-Wno-compat`, `-Wno-unused-binds`, `-Wno-extended-warnings`, `-Wduplicate-exports`, `-Wduplicate-constraints`, `-Wredundant-constraints`, `-Whi-shadowing`, `-Wimplicit-prelude`, `-Woverflowed-literals`, `-Wempty-enumerations`, `-Wmissing-fields`, `-Wmissing-import-lists`, `-Wmissing-methods`, `-Wmissing-signatures`, `-Wmissing-local-sigs`, `-Wmissing-local-signatures`, `-Wname-shadowing`, `-Woverlapping-patterns`, `-Wtype-defaults`, `-Wmonomorphism-restriction`, `-Wunused-top-binds`, `-Wunused-local-binds`, `-Wunused-pattern-binds`, `-Wunused-matches`, `-Wunused-type-patterns`, `-Wunused-foralls`, `-Wunused-record-wildcards`, `-Wredundant-bang-patterns`, `-Wredundant-record-wildcards`, `-Wdeprecated-flags`, `-Wmissing-monadfail-instances`, `-Wdodgy-exports`, `-Wdodgy-imports`, `-Worphans`, `-Wauto-orphans`, `-Widentities`, `-Wtabs`, `-Wunrecognised-pragmas`, `-Wmisplaced-pragmas`, `-Wdodgy-foreign-imports`, `-Wunused-do-bind`, `-Wwrong-do-bind`, `-Wunsafe`, `-Wsafe`, `-Wtrustworthy-safe`, `-Wmissed-specialisations`, `-Wmissed-specializations`, `-Wall-missed-specialisations`, `-Wall-missed-specializations`, `-Wunsupported-calling-conventions`, `-Winline-rule-shadowing`, `-Wpartial-type-signatures`, `-Wmissing-exported-sigs`, `-Wmissing-exported-signatures`, `-Wunticked-promoted-constructors`, `-Wderiving-typeable`, `-Wnoncanonical-monad-instances`, `-Wnoncanonical-monadfail-instances`, `-Wnoncanonical-monoid-instances`, `-Wmissing-pattern-synonym-signatures`, `-Wunrecognised-warning-flags`, `-Wcpp-undef`, `-Wunbanged-strict-patterns`, `-Wmissing-home-modules`, `-Wpartial-fields`, `-Wmissing-export-lists`, `-Winaccessible-code`, `-Wstar-is-type`, `-Wstar-binder`, `-Wimplicit-kind-vars`, `-Wmissing-space-after-bang`, `-Wmissing-deriving-strategies`, `-Wprepositive-qualified-module`, `-Wunused-packages`, `-Winferred-safe-imports`, `-Wmissing-safe-haskell-mode`, `-Wcompat-unqualified-imports`, `-Wderiving-defaults`, `-Winvalid-haddock`, `-Woperator-whitespace-ext-conflict`, `-Woperator-whitespace`, `-Wambiguous-fields`, `-Wimplicit-lift`, `-Wmissing-kind-signatures`, `-Wmissing-poly-kind-signatures`, `-Wmissing-exported-pattern-synonym-signatures`, `-Wredundant-strictness-flags`, `-Wforall-identifier`, `-Wunicode-bidirectional-format-characters`, `-Wgadt-mono-local-binds`, `-Wtype-equality-out-of-scope`, `-Wtype-equality-requires-operators`, `-Wloopy-superclass-solve`, `-Wterm-variable-capture`, `-Wmissing-role-annotations`, `-Wimplicit-rhs-quantification`, `-Wincomplete-export-warnings`, `-Winconsistent-flags`, `-Wno-duplicate-exports`, `-Wno-duplicate-constraints`, `-Wno-redundant-constraints`, `-Wno-hi-shadowing`, `-Wno-implicit-prelude`, `-Wno-overflowed-literals`, `-Wno-empty-enumerations`, `-Wno-missing-fields`, `-Wno-missing-import-lists`, `-Wno-missing-methods`, `-Wno-missing-signatures`, `-Wno-missing-local-sigs`, `-Wno-missing-local-signatures`, `-Wno-name-shadowing`, `-Wno-overlapping-patterns`, `-Wno-type-defaults`, `-Wno-monomorphism-restriction`, `-Wno-unused-top-binds`, `-Wno-unused-local-binds`, `-Wno-unused-pattern-binds`, `-Wno-unused-matches`, `-Wno-unused-type-patterns`, `-Wno-unused-foralls`, `-Wno-unused-record-wildcards`, `-Wno-redundant-bang-patterns`, `-Wno-redundant-record-wildcards`, `-Wno-deprecated-flags`, `-Wno-missing-monadfail-instances`, `-Wno-dodgy-exports`, `-Wno-dodgy-imports`, `-Wno-orphans`, `-Wno-auto-orphans`, `-Wno-identities`, `-Wno-tabs`, `-Wno-unrecognised-pragmas`, `-Wno-misplaced-pragmas`, `-Wno-dodgy-foreign-imports`, `-Wno-unused-do-bind`, `-Wno-wrong-do-bind`, `-Wno-unsafe`, `-Wno-safe`, `-Wno-trustworthy-safe`, `-Wno-missed-specialisations`, `-Wno-missed-specializations`, `-Wno-all-missed-specialisations`, `-Wno-all-missed-specializations`, `-Wno-unsupported-calling-conventions`, `-Wno-inline-rule-shadowing`, `-Wno-partial-type-signatures`, `-Wno-missing-exported-sigs`, `-Wno-missing-exported-signatures`, `-Wno-unticked-promoted-constructors`, `-Wno-deriving-typeable`, `-Wno-noncanonical-monad-instances`, `-Wno-noncanonical-monadfail-instances`, `-Wno-noncanonical-monoid-instances`, `-Wno-missing-pattern-synonym-signatures`, `-Wno-unrecognised-warning-flags`, `-Wno-cpp-undef`, `-Wno-unbanged-strict-patterns`, `-Wno-missing-home-modules`, `-Wno-partial-fields`, `-Wno-missing-export-lists`, `-Wno-inaccessible-code`, `-Wno-star-is-type`, `-Wno-star-binder`, `-Wno-implicit-kind-vars`, `-Wno-missing-space-after-bang`, `-Wno-missing-deriving-strategies`, `-Wno-prepositive-qualified-module`, `-Wno-unused-packages`, `-Wno-inferred-safe-imports`, `-Wno-missing-safe-haskell-mode`, `-Wno-compat-unqualified-imports`, `-Wno-deriving-defaults`, `-Wno-invalid-haddock`, `-Wno-operator-whitespace-ext-conflict`, `-Wno-operator-whitespace`, `-Wno-ambiguous-fields`, `-Wno-implicit-lift`, `-Wno-missing-kind-signatures`, `-Wno-missing-poly-kind-signatures`, `-Wno-missing-exported-pattern-synonym-signatures`, `-Wno-redundant-strictness-flags`, `-Wno-forall-identifier`, `-Wno-unicode-bidirectional-format-characters`, `-Wno-gadt-mono-local-binds`, `-Wno-type-equality-out-of-scope`, `-Wno-type-equality-requires-operators`, `-Wno-loopy-superclass-solve`, `-Wno-term-variable-capture`, `-Wno-missing-role-annotations`, `-Wno-implicit-rhs-quantification`, `-Wno-incomplete-export-warnings`, `-Wno-inconsistent-flags`, `-Werror=duplicate-constraints`, `-Werror=hi-shadowing`, `-Werror=missing-local-sigs`, `-Werror=missing-monadfail-instances`, `-Werror=auto-orphans`, `-Werror=missed-specialisations`, `-Werror=missed-specializations`, `-Werror=all-missed-specialisations`, `-Werror=all-missed-specializations`, `-Werror=missing-exported-sigs`, `-Werror=noncanonical-monadfail-instances`, `-Werror=cpp-undef`, `-Werror=implicit-kind-vars`, `-Werror=missing-space-after-bang`, `-Wwarn=duplicate-constraints`, `-Wwarn=hi-shadowing`, `-Wwarn=missing-local-sigs`, `-Wwarn=missing-monadfail-instances`, `-Wwarn=auto-orphans`, `-Wwarn=missed-specialisations`, `-Wwarn=missed-specializations`, `-Wwarn=all-missed-specialisations`, `-Wwarn=all-missed-specializations`, `-Wwarn=missing-exported-sigs`, `-Wwarn=noncanonical-monadfail-instances`, `-Wwarn=implicit-kind-vars`, `-Wwarn=missing-space-after-bang`, `-Wno-error=duplicate-constraints`, `-Wno-error=hi-shadowing`, `-Wno-error=missing-local-sigs`, `-Wno-error=missing-monadfail-instances`, `-Wno-error=auto-orphans`, `-Wno-error=missed-specialisations`, `-Wno-error=missed-specializations`, `-Wno-error=all-missed-specialisations`, `-Wno-error=all-missed-specializations`, `-Wno-error=missing-exported-sigs`, `-Wno-error=noncanonical-monadfail-instances`, `-Wno-error=implicit-kind-vars`, `-Wno-error=missing-space-after-bang`, `-Wwarnings-deprecations`, `-Wno-warnings-deprecations` | messages | fhc | fhc |
| `-Wsemigroup`, `-Wunsupported-llvm-version`, `-Wmissed-extra-shared-lib`, `-Wno-semigroup`, `-Wno-unsupported-llvm-version`, `-Wno-missed-extra-shared-lib`, `-Werror=semigroup`, `-Werror=unsupported-llvm-version`, `-Werror=missed-extra-shared-lib`, `-Wwarn=semigroup`, `-Wwarn=unsupported-llvm-version`, `-Wwarn=missed-extra-shared-lib`, `-Wwarn=cpp-undef`, `-Wno-error=semigroup`, `-Wno-error=unsupported-llvm-version`, `-Wno-error=missed-extra-shared-lib`, `-Wno-error=cpp-undef` | nothing | fhc | fhc |
| `-Walternative-layout-rule-transitional`, `-Wtyped-holes`, `-Wdeferred-type-errors`, `-Wdeferred-out-of-scope-variables`, `-Wno-alternative-layout-rule-transitional`, `-Wno-typed-holes`, `-Wno-deferred-type-errors`, `-Wno-deferred-out-of-scope-variables` | messages | GHC | GHC |
| `-Werror=alternative-layout-rule-transitional`, `-Werror=typed-holes`, `-Werror=deferred-type-errors`, `-Werror=deferred-out-of-scope-variables` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-Wwarn=alternative-layout-rule-transitional`, `-Wwarn=typed-holes`, `-Wwarn=deferred-type-errors`, `-Wwarn=deferred-out-of-scope-variables`, `-Wno-error=alternative-layout-rule-transitional`, `-Wno-error=typed-holes`, `-Wno-error=deferred-type-errors`, `-Wno-error=deferred-out-of-scope-variables` | whether it is an error, messages | GHC | GHC |

### How messages look

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-fmax-errors`, `-freverse-errors`, `-f(no-)max-valid-hole-fits`, `-f(no-)max-refinement-hole-fits`, `-f(no-)refinement-level-hole-fits`, `-fprint-explicit-foralls`, `-fprint-explicit-kinds`, `-fprint-explicit-coercions`, `-fprint-explicit-runtime-reps`, `-fprint-equality-relations`, `-fprint-unicode-syntax`, `-fprint-expanded-synonyms`, `-fprint-potential-instances`, `-fprint-redundant-promotion-ticks`, `-fshow-warning-groups`, `-fsort-by-subsumption-hole-fits`, `-f(no-)show-hole-matches-of-hole-fits`, `-f(no-)show-type-app-vars-of-hole-fits`, `-fshow-docs-of-hole-fits`, `-funclutter-valid-hole-fits`, `-fno-diagnostics-show-caret`, `-fno-helpful-errors`, `-fno-show-error-context`, `-fno-show-hole-constraints`, `-fno-show-valid-hole-fits`, `-fno-sort-valid-hole-fits`, `-fno-sort-by-size-hole-fits`, `-fno-show-provenance-of-hole-fits`, `-fno-show-type-of-hole-fits`, `-fno-show-type-app-of-hole-fits` | messages | GHC | GHC |
| `-fno-max-errors`, `-fno-reverse-errors`, `-fdiagnostics-show-caret`, `-fhelpful-errors`, `-fshow-error-context`, `-fno-print-explicit-kinds`, `-fno-print-explicit-coercions`, `-fno-print-explicit-runtime-reps`, `-fno-print-equality-relations`, `-fno-print-unicode-syntax`, `-fno-print-expanded-synonyms`, `-fno-print-potential-instances`, `-fno-print-redundant-promotion-ticks` | messages | fhc | GHC |
| `-dppr-user-length`, `-dppr-cols`, `-fdiagnostics-color=auto`, `-fdiagnostics-color=always`, `-fdiagnostics-color=never`, `-f(no-)max-relevant-binds`, `-fmax-uncovered-patterns`, `-fmax-pmcheck-iterations`, `-f(no-)building-cabal-package`, `-f(no-)error-spans`, `-f(no-)hide-source-paths`, `-fshow-hole-constraints`, `-f(no-)show-valid-substitutions`, `-fshow-valid-hole-fits`, `-fsort-valid-hole-fits`, `-fsort-by-size-hole-fits`, `-fshow-provenance-of-hole-fits`, `-fshow-type-of-hole-fits`, `-fshow-type-app-of-hole-fits`, `-fno-print-explicit-foralls`, `-fno-show-warning-groups`, `-fno-sort-by-subsumption-hole-fits`, `-fno-show-docs-of-hole-fits` | messages | fhc | fhc |
| `-fmax-pmcheck-models`, `-f(no-)enable-th-splice-warnings` | messages, code | fhc | fhc |
| `-f(no-)defer-diagnostics`, `-f(no-)keep-going`, `-f(no-)show-loaded-modules` | nothing | fhc | fhc |
| `-f(no-)print-axiom-incomps`, `-f(no-)print-typechecker-elaboration` | messages | fhc or GHC | fhc or GHC |
| `-f(no-)abstract-refinement-hole-fits`, `-fno-unclutter-valid-hole-fits` | nothing | GHC | GHC |

### Files that come out

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-odir`, `-o` | one more code, no code | fhc | GHC |
| `-dyno` | one more dynamic code, no dynamic code | fhc | GHC |
| `-ohi`, `-hidir` | one more interface, no interface | fhc | GHC |
| `-dynohi` | one more dynamic interface, no dynamic interface | fhc | GHC |
| `-osuf` | more files, no code | fhc | GHC |
| `-dynosuf` | one more code, no dynamic code | fhc | GHC |
| `-hcsuf`, `-(no-)haddock`, `-fno-write-if-simplified-core` | interface | fhc | fhc |
| `-hisuf` | more files, no interface | fhc | GHC |
| `-hiesuf` | more files, no `.hie` file | fhc | GHC |
| `-dynhisuf` | one more interface, no dynamic interface | fhc | GHC |
| `-hiedir` | one more `.hie` file, no `.hie` file | fhc | GHC |
| `-tmpdir` | interface, one more C header, more files | fhc or GHC | fhc or GHC |
| `-stubdir` | interface, one more C header, no C header | fhc | fhc |
| `-dumpdir` | more files, no files | GHC | GHC |
| `-outputdir` | one more C header, one more interface, one more code, no C header, no interface, no code | fhc | GHC |
| `-dynamic-too` | one more dynamic interface, one more dynamic code | fhc | GHC |
| `-keep-hc-file`, `-keep-hc-files` | nothing | GHC | GHC |
| `-keep-hscpp-file`, `-keep-hscpp-files`, `-keep-s-file`, `-keep-s-files`, `-dth-dec-file` | more files | GHC | GHC |
| `-keep-llvm-file`, `-keep-llvm-files` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-keep-tmp-files` | interface, one more C header, more files | GHC | GHC |
| `-keep-hi-file`, `-keep-hi-files` | one more interface | fhc | fhc |
| `-no-keep-hi-file`, `-no-keep-hi-files` | no interface | fhc | fhc |
| `-keep-o-file`, `-keep-o-files` | one more code | fhc | fhc |
| `-no-keep-o-file`, `-no-keep-o-files` | no code | fhc | fhc |
| `-haddock-opts` | whether it is an error, messages | fhc | an error of GHC's |
| `-hpcdir` | interface, more files, no files | GHC | GHC |
| `-fno-code` | no interface, no code | GHC | GHC |
| `-f(no-)validate-ide-info` | nothing | fhc | fhc |
| `-fwrite-interface` | one more interface | GHC | GHC |
| `-fwrite-if-simplified-core` | interface | GHC | GHC |
| `-fwrite-ide-info` | interface, one more `.hie` file | fhc | fhc |
| `-fno-write-interface` | no interface | fhc or GHC | fhc or GHC |
| `-fno-write-ide-info` | interface, no `.hie` file | fhc | fhc |

### Packages

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-package-db`, `-package`, `-hide-package`, `-hide-all-packages`, `-syslib` | whether it is an error, messages | fhc | fhc |
| `-clear-package-db`, `-no-global-package-db`, `-plugin-package-id` | whether it is an error, messages | an error of GHC's | fhc |
| `-(no-)user-package-db`, `-this-package-name`, `-hidden-module`, `-reexported-module`, `-hide-all-plugin-packages` | nothing | fhc | fhc |
| `-global-package-db`, `-package-env` | whether it is an error, messages | fhc | an error of GHC's |
| `-package-conf`, `-no-user-package-conf` | messages | fhc | fhc |
| `-package-name`, `-this-unit-id` | interface, code | fhc | fhc |
| `-working-dir`, `-trust` | whether it is an error, messages | GHC | GHC |
| `-plugin-package` | nothing | GHC | fhc |
| `-package-id` | messages | fhc or GHC | fhc or GHC |
| `-ignore-package` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-distrust-all-packages` | nothing | GHC | an error of GHC's |
| `-distrust` | whether it is an error, messages | GHC | an error of GHC's |
| `-instantiated-with`, `-this-component-id` | whether it is an error, messages | an error of GHC's | GHC |

### The preprocessor and other programs

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-cpp`, `-pgmcxx`, `-optl` | whether it is an error, messages | fhc | fhc |
| `-F` | whether it is an error, messages | GHC | GHC |
| `-#include` | messages | fhc | GHC |
| `-pgmlo`, `-pgmlc`, `-pgmlm`, `-pgmi`, `-pgmdll`, `-pgmwindres`, `-optlm`, `-optlo`, `-optlc`, `-opti`, `-optwindres`, `-msse`, `-msse2`, `-msse3`, `-msse4`, `-mbmi`, `-mbmi2`, `-mfma` | nothing | fhc | fhc |
| `-pgmL` | whether it is an error, messages | GHC | fhc or GHC |
| `-pgmP` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-pgmF` | whether it is an error, messages | fhc or GHC | GHC |
| `-pgmc` | messages | GHC | GHC |
| `-pgmc-supports-no-pie` | messages | GHC | fhc |
| `-pgms` | messages | fhc | fhc |
| `-pgma` | messages, code, whether it is an error | GHC | GHC |
| `-pgml` | messages, program | fhc | fhc |
| `-pgml-supports-no-pie` | nothing | GHC | fhc |
| `-pgmar` | library | fhc or GHC | fhc or GHC |
| `-pgmotool`, `-pgminstall_name_tool` | whether it is an error, messages, program | GHC | fhc |
| `-pgmranlib` | whether it is an error, messages, library | fhc or GHC | fhc or GHC |
| `-optL` | code | GHC | GHC |
| `-optP`, `-D`, `-U`, `-I` | interface, code | fhc | fhc |
| `-optF` | code | fhc or GHC | GHC |
| `-optc`, `-optcxx`, `-msse4.2`, `-mavx`, `-mavx2`, `-mavx512cd`, `-mavx512er`, `-mavx512f`, `-mavx512pf`, `-f(no-)version-macros` | code | fhc | fhc |
| `-opta` | code | fhc | GHC |
| `-ghcversion-file` | interface, code | GHC | GHC |

### Linking

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-eventlog`, `-split-objs`, `-framework-path` | messages | fhc | fhc |
| `-debug`, `-threaded`, `-single-threaded`, `-no-hs-main`, `-with-rtsopts`, `-(no-)rtsopts`, `-no-rtsopts-suggestions`, `-f(no-)use-rpaths`, `-f(no-)whole-archive-hs-libs`, `-f(no-)keep-cafs`, `-fcompact-unwind` | program | fhc | fhc |
| `-static` | interface, program | fhc | fhc or GHC |
| `-dynamic` | interface, code, program | fhc | an error of GHC's |
| `-rdynamic`, `-relative-dynlib-paths`, `-(no-)pie`, `-split-sections`, `-dynload`, `-f(no-)embed-manifest`, `-f(no-)gen-manifest`, `-f(no-)shared-implib`, `-f(no-)split-sections` | nothing | fhc | fhc |
| `-copy-libs-when-linking` | whether it is an error, messages | an error of GHC's | fhc |
| `-no-link` | messages, no program | fhc | fhc |
| `-shared` | messages, more files | fhc | fhc |
| `-staticlib` | messages, one more library, no program | GHC | fhc |
| `-dylib-install-name`, `-f(no-)link-rts` | files | fhc | fhc |
| `-L` | whether it is an error, messages | fhc | fhc or GHC |
| `-l`, `-framework` | whether it is an error, messages | fhc | fhc |
| `-no-auto-link-packages` | whether it is an error, messages | **different** | fhc |
| `-rtsopts=all`, `-rtsopts=none`, `-rtsopts=ignore`, `-rtsopts=ignoreAll` | program | fhc | GHC |
| `-rtsopts=some` | nothing | fhc | GHC |
| `-main-is` | interface, code, program | fhc | fhc |
| `-fno-compact-unwind` | messages, program | fhc | fhc |

### Profiling, coverage and debugging

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-prof` | interface, code, program | GHC | an error of GHC's |
| `-ticky` | interface, code, program | GHC | GHC |
| `-ticky-allocd`, `-ticky-dyn-thunk`, `-ticky-tag-checks`, `-fno-prof-auto`, `-fprof-callers`, `-g`, `-finfo-table-map` | interface, code | GHC | GHC |
| `-ticky-LNE`, `-fdistinct-constructor-tables` | interface | GHC | GHC |
| `-ticky-ap-thunk`, `-f(no-)prof-cafs`, `-fprof-late` | code | GHC | GHC |
| `-dipe-stats` | messages | GHC | GHC |
| `-auto-all`, `-auto` | messages, interface, code | fhc or GHC | fhc or GHC |
| `-no-auto-all`, `-no-auto` | messages, interface, code | GHC | GHC |
| `-caf-all` | messages, code | fhc or GHC | fhc or GHC |
| `-no-caf-all` | messages, code | GHC | GHC |
| `-fprof-auto`, `-fprof-auto-top`, `-fprof-auto-exported`, `-fprof-auto-calls`, `-f(no-)prof-count-entries` | interface, code | fhc or GHC | fhc or GHC |
| `-fignore-hpc-changes` | messages, no interface, no code | fhc | fhc |
| `-fhpc` | interface, code, more files | GHC | GHC |
| `-f(no-)prof-manual`, `-f(no-)prof-late-inline`, `-fno-prof-late` | code | fhc or GHC | fhc or GHC |
| `-f(no-)info-table-map-with-stack`, `-f(no-)info-table-map-with-fallback`, `-fno-distinct-constructor-tables` | interface | fhc | fhc |
| `-fno-ignore-hpc-changes` | messages, one more interface, one more code | fhc | fhc |
| `-fno-hpc` | interface, code, no files | fhc | fhc |
| `-fno-info-table-map` | interface, code | fhc | fhc |

### What goes on inside GHC

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-Rghc-timing`, `-dstg-stats`, `-ddump-cmm-cfg`, `-ddump-cmm-cbe`, `-ddump-cmm-switch`, `-ddump-cmm-sp`, `-ddump-cmm-sink`, `-ddump-cmm-caf`, `-ddump-cmm-info`, `-ddump-cmm-thread-sanitizer`, `-ddump-cfg-weights`, `-ddump-core-stats`, `-ddump-asm`, `-ddump-asm-native`, `-ddump-asm-liveness`, `-ddump-asm-regalloc`, `-ddump-asm-regalloc-stages`, `-ddump-asm-stats`, `-ddump-deriv`, `-ddump-ds`, `-ddump-ds-preopt`, `-ddump-foreign`, `-ddump-inlinings`, `-ddump-verbose-inlinings`, `-ddump-rule-firings`, `-ddump-rule-rewrites`, `-ddump-simpl-trace`, `-ddump-occur-anal`, `-ddump-parsed`, `-ddump-parsed-ast`, `-dkeep-comments`, `-ddump-rn`, `-ddump-simpl`, `-ddump-simpl-iterations`, `-ddump-spec`, `-ddump-spec-constr`, `-ddump-prep`, `-ddump-late-cc`, `-ddump-stg-from-core`, `-ddump-stg-unarised`, `-ddump-stg-final`, `-ddump-stg-cg`, `-ddump-stg`, `-ddump-stg-tags`, `-ddump-call-arity`, `-ddump-exitify`, `-ddump-stranal`, `-ddump-str-signatures`, `-ddump-cpranal`, `-ddump-cpr-signatures`, `-ddump-tc`, `-ddump-tc-ast`, `-ddump-hie`, `-ddump-types`, `-ddump-rules`, `-ddump-cse`, `-ddump-float-out`, `-ddump-full-laziness`, `-ddump-float-in`, `-ddump-liberate-case`, `-ddump-static-argument-transformation`, `-ddump-worker-wrapper`, `-ddump-if-trace`, `-ddump-cs-trace`, `-ddump-ec-trace`, `-ddump-splices`, `-ddump-rn-stats`, `-ddump-simpl-stats`, `-ddump-bcos`, `-dsource-stats`, `-dverbose-stg2stg`, `-ddump-hi`, `-ddump-hpc`, `-ddump-ticked`, `-ddump-mod-map`, `-ddump-hi-diffs`, `-dfaststring-stats`, `-ddump-json`, `-dppr-debug`, `-ddump-faststrings`, `-dinline-check`, `-dppr-ticks` | messages | GHC | GHC |
| `-dep-suffix` | `Makefile` | fhc |  |
| `-dep-makefile` | more files, no `Makefile` | fhc |  |
| `-ddump-file-prefix` | more files, no files | GHC | GHC |
| `-dhex-word-literals`, `-dsuppress-all`, `-d(no-)ppr-case-as-let`, `-d(no-)suppress-ticks`, `-d(no-)suppress-stg-free-vars`, `-d(no-)suppress-stg-exts`, `-d(no-)suppress-coercions`, `-d(no-)suppress-coercion-types`, `-d(no-)suppress-idinfo`, `-d(no-)suppress-unfoldings`, `-d(no-)suppress-module-prefixes`, `-d(no-)suppress-type-applications`, `-d(no-)suppress-type-signatures`, `-d(no-)suppress-uniques`, `-d(no-)suppress-core-sizes`, `-dno-ppr-ticks`, `-dno-suppress-stg-reps` | messages | fhc or GHC | fhc or GHC |
| `-ddump-cmm`, `-ddump-cmm-from-stg`, `-ddump-cmm-raw`, `-ddump-cmm-verbose`, `-ddump-cmm-verbose-by-proc`, `-ddump-cmm-cps`, `-ddump-cmm-opt`, `-ddump-rn-trace`, `-ddump-tc-trace`, `-ddump-opt-cmm`, `-dverbose-core2core`, `-ddump-timings`, `-dshow-passes`, `-drule-check` | messages, code | GHC | GHC |
| `-ddump-cmm-proc`, `-ddump-cmm-procmap`, `-ddump-cmm-split`, `-ddump-js`, `-ddump-asm-conflicts`, `-ddump-llvm`, `-ddump-c-backend`, `-ddump-mod-cycles`, `-ddump-view-pattern-commoning`, `-ddump-rtti`, `-ddump-debug`, `-d(no-)debug-output`, `-ddisable-js-minifier` | nothing | GHC | GHC |
| `-ddump-rn-ast` | messages, interface | GHC | GHC |
| `-ddump-minimal-imports` | more files | GHC | GHC |
| `-ddump-to-file` | messages, more files | GHC | GHC |
| `-dlint`, `-dtag-inference-checks` | interface, code | GHC | GHC |
| `-dcore-lint`, `-dlinear-core-lint`, `-dannot-lint`, `-dinitial-unique`, `-dunique-increment` | code | GHC | GHC |
| `-dstg-lint`, `-dcmm-lint`, `-dasm-lint`, `-dno-llvm-mangler` | nothing | fhc | fhc |
| `-dno-typeable-binds` | interface, code | fhc | fhc |
| `-dsuppress-stg-reps`, `-d(no-)suppress-var-kinds` | nothing | fhc or GHC | fhc or GHC |
| `-d(no-)suppress-timestamps`, `-fdump-with-ways` | files | fhc or GHC | fhc or GHC |
| `-fno-dump-with-ways` | more files, no files | fhc or GHC | fhc or GHC |

### Several modules

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-n` | messages | fhc | fhc |
| `-v` | messages | fhc or GHC | GHC |
| `-j` | nothing | fhc | fhc or GHC |
| `-jsem` | nothing | GHC | fhc |
| `-H` | nothing | fhc | fhc |
| `-include-cpp-deps`, `-include-pkg-deps`, `-exclude-module` | `Makefile` | fhc |  |
| `-recomp`, `-fno-force-recomp` | messages, no code | fhc | fhc |
| `-no-recomp`, `-fforce-recomp` | messages, one more code | fhc | fhc |
| `-i` | whether it is an error, messages | fhc | GHC |
| `-fignore-optim-changes` | messages, no interface, no code | fhc | fhc |
| `-fno-ignore-optim-changes` | messages, one more interface, one more code | fhc | fhc |
| `-unit` | whether it is an error, messages | an error of GHC's | **different** |

### GHCi, plugins and other code generators

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-fplugin-opt`, `-fplugin`, `-ffrontend-opt`, `-fplugin-library` | whether it is an error, messages | fhc | an error of GHC's |
| `-fplugin-trustworthy`, `-fbyte-code`, `-fbreak-points`, `-fno-byte-code-and-object-code` | nothing | GHC | GHC |
| `-fclear-plugins`, `-fhistory-size`, `-fasm`, `-f(no-)ghci-history`, `-f(no-)ghci-leak-check`, `-f(no-)ghci-sandbox`, `-f(no-)unoptimized-core-for-interpreter`, `-f(no-)prefer-byte-code` | nothing | fhc | fhc |
| `-fllvm-pass-vectors-in-regs`, `-fvia-c`, `-fvia-C` | messages | fhc | fhc |
| `-fllvm` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-fobject-code` | one more interface, one more code | fhc or GHC | fhc or GHC |
| `-fexternal-interpreter` | interface | GHC | fhc |
| `-fbyte-code-and-object-code` | interface | GHC | GHC |
| `-fno-external-interpreter` | interface | fhc | GHC |
| `-fno-break-points` | nothing | fhc | fhc or GHC |

### Modes

| Options | What they change | Who | In a module |
|---|---|---|---|
| `--merge-objs`, `-C`, `--backpack`, `--frontend` | whether it is an error, messages | an error of GHC's |  |
| `-?`, `--help`, `--show-packages`, `--show-iface`, `--run`, `--interactive`, `-e` | messages | GHC |  |
| `-V`, `--version`, `--numeric-version`, `--info`, `--show-options`, `--supported-languages`, `--supported-extensions`, `--print-project-version`, `--print-project-git-commit-id`, `--print-booter-version`, `--print-stage`, `--print-build-platform`, `--print-host-platform`, `--print-target-platform`, `--print-have-interpreter`, `--print-object-splitting-supported`, `--print-have-native-code-generator`, `--print-support-smp`, `--print-unregisterised`, `--print-tables-next-to-code`, `--print-rts-ways`, `--print-leading-underscore`, `--print-debug-on`, `--print-libdir`, `--print-global-package-db`, `--print-c-compiler-flags`, `--print-c-compiler-link-flags`, `--print-ld-flags`, `--abi-hash` | messages | fhc |  |
| `-c` | one more C header, one more interface, one more code | fhc |  |
| `-M` | one more `Makefile` | fhc |  |
| `-E` | more files | GHC |  |
| `-S` | one more C header, one more interface, more files | GHC |  |
| `--make` | messages, one more C header, one more interface, one more code, one more program | fhc |  |

### Code and optimization

| Options | What they change | Who | In a module |
|---|---|---|---|
| `-fno-state-hack` | interface, code | fhc | GHC |
| `-fno-opt-coercion`, `-f(no-)asm-shortcutting`, `-fcase-merge`, `-fcase-folding`, `-fstg-cse`, `-fcpr-anal`, `-f(no-)dicts-strict`, `-f(no-)excess-precision`, `-ffloat-in`, `-f(no-)block-layout-cfg`, `-f(no-)block-layout-weightless`, `-f(no-)pedantic-bottoms`, `-fcross-module-specialise`, `-fcross-module-specialize`, `-f(no-)specialise-incoherents`, `-fworker-wrapper`, `-fsolve-constant-dicts`, `-f(no-)catch-nonexhaustive-cases` | interface | fhc | fhc |
| `-Onot`, `-f(no-)rewrite-rules` | messages, interface, code | fhc | fhc |
| `-O`, `-fsimplifier-phases`, `-fmax-simplifier-iterations`, `-fdmd-unbox-width`, `-fspec-constr-count`, `-fspec-constr-recursive`, `-f(no-)liberate-case-threshold`, `-ffloat-lam-args`, `-funfolding-creation-threshold`, `-funfolding-use-threshold`, `-funfolding-fun-discount`, `-funfolding-dict-discount`, `-fmax-worker-args`, `-f(no-)PIC`, `-f(no-)call-arity`, `-f(no-)cmm-elim-common-blocks`, `-f(no-)cmm-sink`, `-f(no-)cse`, `-f(no-)stg-lift-lams`, `-f(no-)dicts-cheap`, `-f(no-)do-eta-reduction`, `-f(no-)do-lambda-eta-expansion`, `-f(no-)eager-blackholing`, `-f(no-)enable-rewrite-rules`, `-f(no-)expose-all-unfoldings`, `-f(no-)full-laziness`, `-f(no-)local-float-out`, `-f(no-)local-float-out-top-level`, `-f(no-)ignore-asserts`, `-f(no-)ignore-interface-pragmas`, `-f(no-)irrefutable-tuples`, `-f(no-)late-dmd-anal`, `-f(no-)late-specialise`, `-f(no-)liberate-case`, `-f(no-)loopification`, `-f(no-)omit-interface-pragmas`, `-f(no-)omit-yields`, `-f(no-)pre-inlining`, `-f(no-)spec-constr`, `-f(no-)spec-constr-keen`, `-f(no-)specialise`, `-f(no-)specialize`, `-f(no-)specialise-aggressively`, `-f(no-)specialize-aggressively`, `-f(no-)polymorphic-specialisation`, `-f(no-)inline-generics`, `-f(no-)inline-generics-aggressively`, `-f(no-)static-argument-transformation`, `-f(no-)strictness`, `-f(no-)unbox-small-strict-fields`, `-f(no-)unbox-strict-fields`, `-f(no-)worker-wrapper-cbv`, `-f(no-)num-constant-folding`, `-fno-case-merge`, `-fno-case-folding`, `-fno-stg-cse`, `-fno-cpr-anal`, `-fno-float-in`, `-fno-regs-graph`, `-fno-regs-iterative`, `-fno-cross-module-specialise`, `-fno-cross-module-specialize`, `-fno-worker-wrapper`, `-fno-solve-constant-dicts` | interface, code | fhc | fhc |
| `-fbinary-blob-threshold`, `-fqcs-expansion-fuel`, `-fstrictness-before`, `-ffloat-all-lams`, `-fproc-alignment`, `-fblock-layout-weights`, `-fmax-inline-memcpy-insns`, `-fmax-inline-memset-insns`, `-f(no-)cmm-static-pred`, `-f(no-)expose-internal-symbols`, `-f(no-)family-application-cache` | nothing | fhc | fhc |
| `-fsimpl-tick-factor` | whether it is an error, messages | fhc or GHC | fhc or GHC |
| `-f(no-)spec-constr-threshold`, `-fno-spec-constr-count`, `-fstg-lift-lams-rec-args`, `-fstg-lift-lams-rec-args-any`, `-fstg-lift-lams-non-rec-args`, `-fstg-lift-lams-non-rec-args-any`, `-f(no-)stg-lift-lams-known`, `-funfolding-case-threshold`, `-funfolding-case-scaling`, `-fmax-inline-alloc-size`, `-f(no-)exitification`, `-f(no-)external-dynamic-refs`, `-f(no-)optimal-applicative-do`, `-f(no-)check-prim-bounds`, `-f(no-)core-constant-folding`, `-f(no-)fast-pap-calls`, `-f(no-)cmm-control-flow`, `-fno-cmm-thread-sanitizer` | code | fhc | fhc |
| `-freduction-depth`, `-fgivens-expansion-fuel`, `-fwanteds-expansion-fuel`, `-fcontext-stack`, `-ftype-function-depth`, `-fno-alignment-sanitisation` | whether it is an error, messages | fhc | fhc |
| `-fconstraint-solver-iterations`, `-falignment-sanitisation`, `-fno-defer-type-errors` | whether it is an error, messages | an error of GHC's | an error of GHC's |
| `-funfolding-keeness-factor`, `-f(no-)PIE`, `-fno-defer-typed-holes`, `-fno-defer-out-of-scope-variables`, `-fno-dmd-tx-dict-sel`, `-fno-fun-to-thunk` | messages | fhc | fhc |
| `-fdefer-type-errors` | whether it is an error, messages | GHC | GHC |
| `-fdefer-typed-holes`, `-fdefer-out-of-scope-variables` | messages | GHC | GHC |
| `-fdmd-tx-dict-sel`, `-ffun-to-thunk` | messages, interface | fhc | fhc |
| `-fregs-graph`, `-fregs-iterative` | interface, code | GHC | GHC |
| `-fcmm-thread-sanitizer` | code | GHC | GHC |

## How the options are tested

    tests/flags/run.sh                     # the options that are about neither an extension nor a warning, and every tenth other one: about a minute
    tests/flags/run.py -j 8                # all, with all words of a line in options.txt; answers are remembered until fhc changes
    tests/flags/run.py --part 2/4          # every fourth test
    tests/flags/run.py -fspec-constr '-Wno-error=*'   # these options
    tests/flags/run.py --show -dppr-cols   # the same, with both answers
    tests/flags/run.py --page              # writes this page

`samples.txt` has the modules, `options.txt` says which of them an option needs, with which value and which other options, and `reasons.txt` has the reasons on this page. Extensions and
warnings have a module each (`extensions.txt`, `warnings.txt`). A test compiles the module with GHC twice, with the option and without it, which gives the column "What it changes", and
once with fhc. `used.py` counts the packages of Stackage LTS 23.28 (3,184 of them) that ask for an option, in a `.cabal` file or in a module.
