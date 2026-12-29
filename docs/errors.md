# Errors and warnings: what is tested

fhc prints errors and warnings itself, in GHC's words. `tests/errors` has at least one module or build for each code (`[GHC-88464]`) that GHC 9.8.4 can print, with GHC's own
output beside it, and compares every byte and the exit code. [messages.md](messages.md) says how the messages are made.

    tests/errors/run.py                    # all tests, less than a minute; the results of the last build are remembered
    tests/errors/run.py --part 1/4         # every fourth test
    tests/errors/run.py names/ Deriving    # those whose names have one of these words
    tests/errors/run.py --accept NAME      # asks GHC, and writes its answer to NAME.txt
    tests/errors/codes.py                  # writes the tables of this page

If fhc has no words for an error, it lets GHC compile the module, so the user still sees GHC's message, only later. `tests/errors/known.txt` lists these tests, and those where fhc
says something else than GHC. A test fails if it does anything but what that list says.

## Mistakes in real packages

`tests/errors/packages.py` makes ten mistakes in each package of a [Stackage](https://www.stackage.org) snapshot, one at a time, and compares all that fhc says about each with GHC's
words. Four of the ten are of the kinds that people make most, such as a missing import or an argument too many; the others are drawn from all kinds of `tests/errors/edits.py`.

    tests/errors/packages.py run --minutes 1    # goes on with the next packages
    tests/errors/packages.py show               # each mistake where fhc doesn't have GHC's words

<!-- written by tests/errors/packages.py report --write -->
**fhc reports 1,740 of 1,750 mistakes in GHC's words**, in modules of 204 packages. The mistakes are of 52 kinds.

| The others | Mistakes | In |
|---|---|---|
| left to GHC | 10 | integer-conversion-0.1.1 |
<!-- end of packages.py -->

## The programs of GHC's own test suite

`tests/errors/suite.py` compiles the programs of [GHC's test suite](https://downloads.haskell.org/ghc/9.8.4/) with fhc's `ghc` and with GHC 9.8.4, and compares all that both say, byte for
byte, and how they end. The suite isn't a part of this repository; `GHC_TESTS` names its folder `testsuite/tests`.

    tests/errors/suite.py run should_fail       # the programs that GHC has to refuse
    tests/errors/suite.py run should_compile    # the programs that it accepts, many of them with a warning
    tests/errors/suite.py show                  # each program about which fhc says something else

<!-- written by tests/errors/suite.py report --write -->
**Of the 5,436 modules that GHC accepts, fhc compiles 5,260 to the same interface and object files, byte for byte.** It leaves 170 to GHC; for 6 something differs.

**fhc says the same as GHC about 2,367 of the 2,455 modules that GHC refuses, and about 559 of the 660 that it only warns of.**

| Folder | Refused by GHC | In GHC's words | Left to GHC | Other words | With warnings | In GHC's words | Left to GHC | Other words |
|---|---|---|---|---|---|---|---|---|
| typecheck | 696 | 687 | 8 | 1 | 111 | 106 | 4 | 1 |
| rename | 186 | 185 | 1 |  | 74 | 74 |  |  |
| parser | 212 | 204 | 8 |  | 24 | 22 | 2 |  |
| th | 143 | 129 | 13 | 1 | 57 | 12 | 45 |  |
| indexed-types | 155 | 155 |  |  | 20 | 20 |  |  |
| module | 110 | 110 |  |  | 9 | 9 |  |  |
| partial-sigs | 65 | 65 |  |  | 40 | 39 | 1 |  |
| polykinds | 93 | 92 | 1 |  | 1 |  | 1 |  |
| deriving | 79 | 78 | 1 |  | 14 | 14 |  |  |
| safeHaskell | 61 | 45 | 16 |  | 29 | 27 | 2 |  |
| rep-poly | 75 | 68 | 7 |  |  |  |  |  |
| dependent | 69 | 68 | 1 |  | 3 | 3 |  |  |
| overloadedrecflds | 54 | 51 | 3 |  | 7 | 7 |  |  |
| warnings | 23 | 22 | 1 |  | 38 | 38 |  |  |
| patsyn | 47 | 46 | 1 |  | 7 | 7 |  |  |
| linear | 44 | 44 |  |  |  |  |  |  |
| saks | 40 | 40 |  |  | 2 |  | 2 |  |
| deSugar |  |  |  |  | 41 | 41 |  |  |
| driver | 27 | 18 | 9 |  | 13 | 12 | 1 |  |
| simplCore | 8 | 8 |  |  | 29 | 18 | 11 |  |
| ffi | 18 | 18 |  |  | 13 | 12 | 1 |  |
| gadt | 23 | 23 |  |  | 5 | 5 |  |  |
| quotes | 27 | 27 |  |  | 1 |  | 1 |  |
| generics | 17 | 17 |  |  | 6 | 2 | 4 |  |
| codeGen | 9 | 8 | 1 |  | 12 | 12 |  |  |
| pmcheck |  |  |  |  | 21 | 21 |  |  |
| hiefile | 6 | 6 |  |  | 14 |  | 14 |  |
| 37 others | 168 | 153 | 14 | 1 | 69 | 58 | 11 |  |
| **All** | 2455 | 2367 | 85 | 3 | 660 | 559 | 100 | 1 |
<!-- end of suite.py -->

## Codes

<!-- written by tests/errors/codes.py -->
| Who reports it | Codes | 9.8.4 can print | GHC's words | GHC's words, but not in every test | Left to GHC | Other words |
|---|---|---|---|---|---|---|
| Desugarer | 26 | 26 | 24 |  | 2 |  |
| Parser | 118 | 116 | 109 | 3 | 4 |  |
| Driver | 29 | 27 | 20 |  | 5 | 2 |
| Constraint solver | 21 | 17 | 12 | 2 |  | 3 |
| Renamer and type checker | 340 | 306 | 300 |  | 4 | 2 |
| Template Haskell | 44 | 42 | 41 |  | 1 |  |
| Foreign functions | 14 | 14 | 14 |  |  |  |
| Interface files | 15 | 12 | 4 |  | 5 | 3 |
| Names that are not in scope | 8 | 8 | 6 |  | 1 | 1 |
| Deriving | 27 | 24 | 24 |  |  |  |
| hs-boot files | 6 | 4 | 4 |  |  |  |
| Codes of earlier versions | 11 | 0 |  |  |  |  |
| **All** | 659 | 596 | 558 | 5 | 22 | 11 |

1192 modules and builds show them: fhc has GHC's words in 1144, leaves 33 to GHC, and says something else in 15.

## Other words than GHC's

| Why | Codes | Tests |
|---|---|---|
| fhc names files from the project's folder, cabal from the package's | 83865, 87110 | builds/ErrorInDependency, builds/ModuleMissingBelow, +2 |
| names of files that fhc keeps in another place | – | builds/HscError, builds/HscTypo, +1 |
| `ghc --make` still knows where names are in modules that it has just compiled | 43085, 76037, 87543 | builds/InstanceTwice, builds/NamesOfOtherModules |
| GHC also counts the instances in packages that it has read for other modules that are up to date | 39999 | builds/InstancesBeside |
| another internal number in a name | 88986 | types/PatSynEscapedCoercion |
| fhc doesn't compare the hashes of the interface files for static and dynamic code | 47808, 54709 | commands/DynamicHashMismatch |
| fhc links a module that isn't listed, after GHC's warning about it | 32850 | builds/ModuleNotListedLinked |
| the library that cabal has registered still has the module, so GHC calls the package hidden | 87110 | builds/ModuleRemoved |
| the order of the warnings of two modules | 93741 | builds/OptionUnknownInPragma |

## Left to GHC

| Why | Codes | Tests |
|---|---|---|
| interface files that are gone or broken | 22211, 47808, 51294, 53693 | commands/InterfaceChanged, commands/InterfaceChangedReexport, +6 |
| rare messages that fhc has no words for | 03790, 19551, 52083, 66043, 69441, 95822 | parser/CommandShapes, solver/SimplifierTooManyIterations, +3 |
| `OverloadedRecordUpdate` | 57365, 65945, 94863 | names/NoFieldPunsRecordDot, names/NoRebindableSyntaxRecordDot, +1 |
| `-fprint-unicode-syntax` and `-fprint-typechecker-elaboration` | 25897, 83865 | everyday/PrintingElaboration, everyday/PrintingUnicode |
| plugins | 86463 | commands/PluginMissing, splices/AddInvalidCorePlugin |
| several packages in one run (`-unit`) | 03271 | commands/HomePackagesNotClosed, commands/SeveralUnits |
| wrong syntax in `.cmm` files | 09848, 58481, 75725 | commands/CmmErrors, commands/CmmLexer |
| Backpack | 66004 | commands/Signature |
| `-hidden-module` and `-reexported-module` | 38189, 68286 | commands/UnknownHiddenModules |
| `-prof` | 88719 | interfaces/MissingPackageWayFiles |
| `AlternativeLayoutRuleTransitional` | 58481, 93617 | parser/WarnTransitionalLayoutBar |
| files that aren't there or can't be written | – | commands/OutputNotWritable |
| modes of `ghc` that don't compile a module (`-S`, `-e`) | 77799, 88464 | commands/StaticPointersInExpression |
| modules under other names (`-package "P (A as B)"`) | 45102 | interfaces/MultiplePackages |
| programs named by `-F -pgmF` | – | commands/PreprocessorFails |
| questions of a splice that GHC can't answer | 76037, 76329, 83865 | splices/ReifyInstancesWrong |

## Codes that GHC 9.8.4 doesn't print

| Why | Codes |
|---|---|
| only an earlier GHC printed it; the number stays taken | 12222 TcRnIllegalInstanceHeadDecl, 56538 TcRnNoClassInstHead, 40027 TcRnNameByTemplateHaskellQuote, 69639 TcRnIllegalBindingOfBuiltIn, 40887 TcRnMixedSelectors, 06203 TcRnBadBootFamInstDecl, 11247 TcRnBindInBootFile, 39180 TcRnUnexpectedTypeSplice, 45054 PsErrUnexpectedTypeAppInDecl, 88634 TcRnUnpromotableThing, 34699 UntouchableVariable |
| only with Backpack | 44524 PsErrExpectedHyphen, 44188 TcRnIdNotExportedFromModuleSig, 50058 TcRnIdNotExportedFromLocalSig, 93006 TcRnIllegalHsigDefaultMethods, 93007 TcRnHsigFixityMismatch, 93011 TcRnHsigMissingModuleExport, 93008 HsigShapeSortMismatch, 93009 HsigShapeNotUnifiable, 12424 BadReexportedBootThing |
| nothing in 9.8.4 makes this message | 19971 DriverBackpackModuleNotFound, 81325 ExpectingMoreArguments, 78125 AmbiguityPreventsSolvingCt, 63055 TcRnFieldUpdateInvalidType, 91382 TcRnIllegalKindSignature, 93010 TcRnHsigNoIface, 52243 TcRnInterfaceLookupError, 92057 ImportLookupAmbiguous |
| only in GHCi | 17999 TcRnGhciUnliftedBind, 44990 TcRnGhciMonadLookupFail, 10372 LookupInstErrNotExact, 10373 LookupInstErrFlexiVar, 10374 LookupInstErrNotFound |
| only when GHC itself has a bug | 22221 TyVarRoleMismatch, 99991 TyVarMissingInEnv, 92834 BadCoercionRole |
| GHC 9.8.4 hangs in place of printing it (`newtype T where A, B :: Int -> T`) | 16409 TcRnMultipleConForNewtype |
| GHC 9.8.4 reports the mismatch of the kinds in its place, with 18872 or 83865 | 06200 BlockedEquality |
| GHC prints its words without the number (commands/InterfaceChanged) | 83249 Can'tFindNameInInterface |
| GHC prints its words without the number (commands/InterfaceDeleted) | 94559 CouldntFindInFiles |
| Template Haskell has no declaration that stands for a splice | 17599 AddTopDeclsUnexpectedDeclarationSplice |
| all other things in the place of a value are refused before, each with its own code | 01570 TcRnExpectedValueId |
| is only a part of 58291 | 37542 DerivErrMustHaveExactlyOneConstructor |
| is only a part of 83865 | 89223 KindMismatch |
| only for a tree without places, which only a program with GHC's API can make | 84170 TcRnModMissingRealSrcSpan |
| only for parts of types that Template Haskell leaves out before | 75721 CannotRepresentType |
| only in GHCi, for a foreign export | 03355 TcRnIllegalForeignDeclBackend |
| only in a GHC without an interpreter | 66649 TcRnIgnoringAnnotations |
| only the interface of a hs-boot file is looked for at this place | 75429 CircularImport |
| only with a plugin | 01687 TcRnUnsafeDueToPlugin |
| the export lists are compared before, and refused with 91999 | 63610 MissingBootDefinition |
| the import itself fails before, with 87110 | 37141 DriverCannotLoadInterfaceFile |
| the kind is refused before, with 83865 | 45539 DerivErrMustHaveSomeParameters |
| the kind is refused before, with 83865: all classes that GHC derives have one parameter | 63388 DerivErrNotAClass |
| the lexer refuses the character before, with 21231 | 17268 TcRnCharLiteralOutOfRange |
| the name is refused before, with 18208, or gets the warning 75356 | 94558 TcRnExportHiddenComponents |
| the parser accepts no pragma that this is about | 88293 TcRnUnexpectedPragmas |
| the parser never makes the piece of a declaration that this is about | 85316 PsErrMalformedDecl |
| the pragma is refused before, with 87866 | 72520 TcRnIgnoreSpecialisePragmaOnDefMethod |
| the renamer refuses the context before, with 18403 | 61072 TcRnGADTDataContext |
| the type that GHC looks at is always a new variable, so its check never fails; 25897 comes later | 55868 TcRnArrowIfThenElsePredDependsOnResultTy |
| two pragmas for one name are refused before, with 31744 | 96665 TcRnMultipleInlinePragmas |
| without the extension the text is no quasi-quote for the lexer | 77343 TcRnIllegalQuasiQuotes |

## All codes

The tests are in `tests/errors`.

### Desugarer

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 10190 | DsEmptyEnumeration | warnings/EmptyEnumeration | GHC's words |
| 04214 | DsIdentitiesFound | warnings/IdentitiesFound | GHC's words |
| 97441 | DsOverflowedLiterals | warnings/OverflowedLiterals, warnings/OverflowedLiteralsNegative | GHC's words |
| 38520 | DsRedundantBangPatterns | warnings/RedundantBangPatterns | GHC's words |
| 53633 | DsOverlappingPatterns | everyday/WarnPatterns, solver/InaccessibleCode, +1 | GHC's words |
| 94210 | DsInaccessibleRhs | warnings/InaccessibleRhs, warnings/MaxPmCheckModelsReached | GHC's words |
| 61505 | DsMaxPmCheckModelsReached | warnings/MaxPmCheckModelsReached | GHC's words |
| 62161 | DsNonExhaustivePatterns | warnings/GuardsNotExhaustive, everyday/WarnPatterns, +9 | GHC's words |
| 48099 | DsTopLevelBindsNotAllowed | StrictTopLevel | GHC's words |
| 93315 | DsUselessSpecialiseForClassMethodSelector | warnings/UselessSpecialiseForClassMethodSelector | GHC's words |
| 38524 | DsUselessSpecialiseForNoInlineFunction | warnings/UselessSpecialiseForNoInlineFunction | GHC's words |
| 59840 | DsMultiplicityCoercionsNotSupported | MultiplicityWitness | GHC's words |
| 58181 | DsOrphanRule | warnings/OrphanRule | GHC's words |
| 69441 | DsRuleLhsTooComplicated | warnings/RuleLhsTooComplicated | left to GHC |
| 00828 | DsRuleIgnoredDueToConstructor | warnings/RuleIgnoredDueToConstructor | GHC's words |
| 40548 | DsRuleBindersNotBound | warnings/RuleBindersNotBound | GHC's words |
| 17879 | DsLazyPatCantBindVarsOfUnliftedType | UnliftedBindings | GHC's words |
| 65904 | DsNotYetHandledByTH | QuotedAmbiguousUpdate, QuotedComprehension, +11 | GHC's words |
| 19551 | DsAggregatedViewExpressions | warnings/AggregatedViewExpressions | left to GHC |
| 21030 | DsUnbangedStrictPatterns | warnings/UnbangedStrictPatterns | GHC's words |
| 20036 | DsCannotMixPolyAndUnliftedBindings | UnliftedBindings | GHC's words |
| 08838 | DsWrongDoBind | warnings/WrongDoBind | GHC's words |
| 81995 | DsUnusedDoBind | warnings/UnusedDoBind, everyday/WarnUnused, +1 | GHC's words |
| 20185 | DsRecBindsNotAllowedForUnliftedTys | UnliftedBindings | GHC's words |
| 95396 | DsRuleMightInlineFirst | warnings/RuleMightInlineFirst | GHC's words |
| 87502 | DsAnotherRuleMightFireFirst | warnings/AnotherRuleMightFireFirst | GHC's words |

### Parser

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 68686 | PsErrParseLanguagePragma | HeadDash, HeadDigit, +9 | GHC's words |
| 46537 | PsErrUnsupportedExt | HeadAfterOthers, HeadCpp, +9 | GHC's words |
| 24342 | PsErrParseOptionsPragma | HeadOpenQuote, HeadQuotes | GHC's words |
| 04924 | PsErrUnknownOptionsPragma | HeadOptionExtension, commands/UnknownFlagsInPragma | GHC's words |
| 03272 | PsWarnBidirectionalFormatChars | parser/BidirectionalFormatCharsTwo, parser/WarnBidirectionalFormatChars | GHC's words |
| 94817 | PsWarnTab | everyday/LayoutTabs, ParseHeaderBehind, +3 | GHC's words |
| 93617 | PsWarnTransitionalLayout | parser/WarnTransitionalLayoutBar | left to GHC |
| 47082 | PsWarnOperatorWhitespaceExtConflict | parser/OperatorWhitespaceMultiplicity, parser/WarnOperatorWhitespaceExtConflict, +6 | GHC's words |
| 40798 | PsWarnOperatorWhitespace | parser/OperatorWhitespaceTight, parser/WarnOperatorWhitespace | GHC's words |
| 94458 | PsWarnHaddockInvalidPos | warnings/HaddockInvalidPos, HaddockComments | GHC's words |
| 05641 | PsWarnHaddockIgnoreMulti | warnings/HaddockIgnoreMulti, HaddockComments | GHC's words |
| 21887 | PsWarnStarBinder | parser/WarnStarBinder | GHC's words |
| 39567 | PsWarnStarIsType | ParseInferredInstance, ParseStarLater, +4 | GHC's words |
| 42044 | PsWarnUnrecognisedPragma | parser/WarnUnrecognisedPragma, parser/WarnUnrecognisedPragmaTypo | GHC's words |
| 28007 | PsWarnMisplacedPragma | parser/MisplacedHeaderPragmas, parser/WarnMisplacedPragma | GHC's words |
| 07924 | PsWarnImportPreQualified | ParseHeaderGarbage | GHC's words |
| 21231 | PsErrLexer | ParseHashInDo, ParseHashLine, +9 | GHC's words |
| 75725 | PsErrCmmLexer | commands/CmmLexer | left to GHC |
| 09848 | PsErrCmmParser | commands/CmmErrors | left to GHC |
| 58481 | PsErrParse | ParseArrowType, ParseAtPrimString, +80 | GHC's words, one test left to GHC |
| 84077 | PsErrTypeAppWithoutSpace | parser/TypeAppWithoutSpace | GHC's words |
| 27207 | PsErrLazyPatWithoutSpace | parser/LazyPatWithoutSpace | GHC's words |
| 95644 | PsErrBangPatWithoutSpace | ParseStarNoted, parser/BangPatInExpr, +2 | GHC's words |
| 45106 | PsErrInvalidInfixHole | parser/InvalidInfixHole | GHC's words |
| 44524 | PsErrExpectedHyphen |  | – |
| 76176 | PsErrSpaceInSCC | ParseCostCentreSpaces, ParseCostCentreSpaces2 | GHC's words |
| 11861 | PsErrEmptyDoubleQuotes | ParseEmptyChar, parser/QuoteWithoutName | GHC's words |
| 51179 | PsErrLambdaCase | builds/LanguageMissing, everyday/ExtensionsOff, +2 | GHC's words |
| 71614 | PsErrEmptyLambda | ParsePrimString | GHC's words |
| 31574 | PsErrLinearFunction | ParseLinear, ParseLollipop | GHC's words |
| 28985 | PsErrMultiWayIf | everyday/ExtensionsOffTuple, ParseSugar | GHC's words |
| 82135 | PsErrOverloadedRecordUpdateNotEnabled | ParseDotUpdate | GHC's words |
| 62330 | PsErrNumUnderscores | parser/NumUnderscores, parser/NumUnderscoresFloat, +3 | GHC's words |
| 79767 | PsErrIllegalBangPattern | ParseBang, everyday/ExtensionsOffBang | GHC's words |
| 26832 | PsErrOverloadedRecordDotInvalid | ParseDotConstruct, ParseDotPattern | GHC's words |
| 89515 | PsErrIllegalPatSynExport | ParseBundle2 | GHC's words |
| 94863 | PsErrOverloadedRecordUpdateNoQualifiedFields | parser/OverloadedRecordUpdateNoQualifiedFields | left to GHC |
| 25955 | PsErrExplicitForall | NoRankN, everyday/ExtensionsOffForall, +1 | GHC's words |
| 40280 | PsErrIllegalQualifiedDo | parser/IllegalQualifiedDo, parser/IllegalQualifiedMdo | GHC's words |
| 54089 | PsErrQualifiedDoInCmd | parser/QualifiedDoInCmd | GHC's words |
| 28021 | PsErrRecordSyntaxInPatSynDecl | ParseRecordBuilder | GHC's words |
| 13248 | PsErrEmptyWhereInPatSynDecl | ParseEmptyBuilder | GHC's words |
| 24737 | PsErrInvalidWhereBindInPatSynDecl | ParseOtherBuilder, ParseOtherBuilder2 | GHC's words |
| 65536 | PsErrNoSingleWhereBindInPatSynDecl | ParseSignatureBuilder | GHC's words |
| 08451 | PsErrDeclSpliceNotAtTopLevel | parser/DeclSpliceNotAtTopLevel | GHC's words |
| 42569 | PsErrMultipleNamesInStandaloneKindSignature | ParseKindSignatures | GHC's words |
| 47007 | PsErrIllegalExplicitNamespace | ParseNamespace | GHC's words |
| 85314 | PsErrUnallowedPragma | ParsePragmaOperand | GHC's words |
| 87491 | PsErrImportPostQualified | ParseHeaderFirst, everyday/ExtensionsOffQualified, +1 | GHC's words |
| 05661 | PsErrImportQualifiedTwice | ParsePostQualified | GHC's words |
| 81284 | PsErrIllegalImportBundleForm | ParseBundle | GHC's words |
| 50396 | PsErrInvalidRuleActivationMarker | parser/InvalidRuleActivationMarker | GHC's words |
| 16849 | PsErrMissingBlock | parser/MissingBlock | GHC's words |
| 09550 | PsErrUnsupportedBoxedSumExpr | ParseBoxedSum, ParseBoxedSum2, +1 | GHC's words |
| 16863 | PsErrUnsupportedBoxedSumPat | parser/UnsupportedBoxedSumPat | GHC's words |
| 73413 | PsErrUnexpectedQualifiedConstructor | ParseKindSigQualified, ParseQualifiedKind | GHC's words |
| 09646 | PsErrTupleSectionInPat | parser/TupleSectionInPat | GHC's words |
| 24180 | PsErrOpFewArgs | ParseLonelyPlus, ParseLonelyStar, +4 | GHC's words |
| 18208 | PsErrVarForTyCon | ParseOperatorSubordinates, ParseSubordinates, +2 | GHC's words |
| 26204 | PsErrMalformedEntityString | ForeignEntity | GHC's words |
| 70712 | PsErrDotsInRecordUpdate | ParseDots | GHC's words |
| 46574 | PsErrInvalidDataCon | ParseBareRecord | GHC's words |
| 30670 | PsErrInvalidInfixDataCon | ParseConOperators, ParseConTick | GHC's words |
| 80236 | PsErrIllegalPromotionQuoteDataCon | ParseConTick | GHC's words |
| 40845 | PsErrUnpackDataCon | parser/UnpackDataCon | GHC's words |
| 83653 | PsErrUnexpectedKindAppInDataCon | parser/UnexpectedKindAppInDataCon | GHC's words |
| 08195 | PsErrInvalidRecordCon | parser/InvalidRecordCon | GHC's words |
| 69925 | PsErrIllegalUnboxedStringInPat | ParseUnboxedPattern | GHC's words |
| 76595 | PsErrIllegalUnboxedFloatingLitInPat | ParseUnboxedPattern | GHC's words |
| 06446 | PsErrDoNotationInPat | ParseDoPattern, parser/DoInPat | GHC's words |
| 45696 | PsErrIfThenElseInPat | parser/IfThenElseInPat | GHC's words |
| 07636 | PsErrLambdaCaseInPat | parser/LambdaCaseInPat, parser/LambdaCasesInPat | GHC's words |
| 53786 | PsErrCaseInPat | parser/CaseInPat | GHC's words |
| 78892 | PsErrLetInPat | parser/LetInPat | GHC's words |
| 00482 | PsErrLambdaInPat | ParseLambdaPattern, ParseViewLambda, +1 | GHC's words |
| 04584 | PsErrArrowExprInPat | ParseSectionPattern, parser/ParseLeftOpSectionInPat, +1 | GHC's words |
| 98980 | PsErrArrowCmdInPat | parser/ArrowCmdInPat, parser/ArrowCmdInPatRight, +1 | GHC's words |
| 66043 | PsErrArrowCmdInExpr | parser/ArrowCmdInExpr, parser/ArrowCmdInExprLeft, +3 | GHC's words, one test left to GHC |
| 66228 | PsErrViewPatInExpr | ParseViewTwice, ParseWarnedTwice, +1 | GHC's words |
| 12178 | PsErrLambdaCmdInFunAppCmd | parser/LambdaCmdInFunAppCmd | GHC's words |
| 92971 | PsErrCaseCmdInFunAppCmd | parser/CaseCmdInFunAppCmd | GHC's words |
| 47171 | PsErrLambdaCaseCmdInFunAppCmd | parser/LambdaCaseCmdInFunAppCmd, parser/CommandParts | GHC's words |
| 97005 | PsErrIfCmdInFunAppCmd | parser/IfCmdInFunAppCmd | GHC's words |
| 70526 | PsErrLetCmdInFunAppCmd | parser/LetCmdInFunAppCmd | GHC's words |
| 77808 | PsErrDoCmdInFunAppCmd | parser/DoCmdInFunAppCmd | GHC's words |
| 52095 | PsErrDoInFunAppExpr | everyday/LayoutDo, parser/DoInFunAppExpr, +2 | GHC's words |
| 67630 | PsErrMDoInFunAppExpr | parser/MDoInFunAppExpr | GHC's words |
| 06074 | PsErrLambdaInFunAppExpr | parser/LambdaInFunAppExpr, ParseBlock | GHC's words |
| 25037 | PsErrCaseInFunAppExpr | parser/CaseInFunAppExpr | GHC's words |
| 77182 | PsErrLambdaCaseInFunAppExpr | parser/LambdaCaseInFunAppExpr, parser/LambdaCasesInFunAppExpr | GHC's words |
| 90355 | PsErrLetInFunAppExpr | parser/LetInFunAppExpr | GHC's words |
| 01239 | PsErrIfInFunAppExpr | parser/IfInFunAppExpr | GHC's words |
| 04807 | PsErrProcInFunAppExpr | parser/ProcInFunAppExpr | GHC's words |
| 47568 | PsErrMalformedTyOrClDecl | ParseClassColon, ParseFamilyNameless, +3 | GHC's words |
| 36952 | PsErrIllegalWhereInDataDecl | ParseEmptyWhere | GHC's words |
| 87429 | PsErrIllegalDataTypeContext | ParseDatatypeContexts | GHC's words |
| 43080 | PsErrPrimStringInvalidChar | ParsePrimString | GHC's words |
| 33856 | PsErrSuffixAT | parser/SuffixAT | GHC's words |
| 25078 | PsErrPrecedenceOutOfRange | parser/PrecedenceOutOfRange | GHC's words |
| 75254 | PsErrSemiColonsInCondExpr | ParseSemicolons, parser/SemiColonsInCondExpr | GHC's words |
| 18910 | PsErrSemiColonsInCondCmd | parser/SemiColonsInCondCmd, parser/CommandParts | GHC's words |
| 08382 | PsErrAtInPatPos | ParseSpacedAs3, ParseSpacedAsTwice, +2 | GHC's words |
| 66418 | PsErrParseErrorOnInput | parser/ParseErrorOnInput | GHC's words |
| 85316 | PsErrMalformedDecl |  | – |
| 25742 | PsErrNotADataCon | ParseConArrow, ParseConLower, +3 | GHC's words |
| 57342 | PsErrInferredTypeVarNotAllowed | ParseInferredBinder, ParseInferredEquation, +2 | GHC's words |
| 65719 | PsErrIllegalTraditionalRecordSyntax | parser/IllegalTraditionalRecordPattern, parser/IllegalTraditionalRecordSyntax, +2 | GHC's words |
| 03790 | PsErrParseErrorInCmd | arrows/CommandRecordUpdate, arrows/CommandRecordUpdateOfCommands, +6 | GHC's words, one test left to GHC |
| 07626 | PsErrInPat | ParseOperatorClause, ParsePattern, +7 | GHC's words |
| 09009 | PsErrIllegalRoleName | ParseRole, ParseRoleUnknown | GHC's words |
| 94426 | PsErrInvalidTypeSignature | ParseForeign, ParsePatternSignature, +3 | GHC's words |
| 77878 | PsErrUnexpectedTypeInDecl | ParseDataHead, ParseFamilyHead, +1 | GHC's words |
| 21926 | PsErrInvalidPackageName | ParsePackageName | GHC's words |
| 72516 | PsErrParseRightOpSectionInPat | parser/ParseRightOpSectionInPat | GHC's words |
| 37475 | PsErrIllegalGadtRecordMultiplicity | ParseGadtArrow | GHC's words |
| 72744 | PsErrInvalidCApiImport | parser/InvalidCApiImport | GHC's words |
| 05380 | PsErrMultipleConForNewtype | ParseNewtype, types/MultipleConForNewtype, +1 | GHC's words |
| 31623 | PsErrUnicodeCharLooksLike | parser/UnicodeCharLooksLike, parser/UnicodeCharLooksLikeQuote | GHC's words |

### Driver

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 32850 | DriverMissingHomeModules | builds/ModuleNotListed, builds/ModuleNotListedLinked, +2 | other words in one test |
| 38189 | DriverUnknownHiddenModules | commands/UnknownHiddenModules | left to GHC |
| 68286 | DriverUnknownReexportedModules | commands/UnknownHiddenModules | left to GHC |
| 42258 | DriverUnusedPackages | commands/UnusedPackages | GHC's words |
| 88907 | DriverUnnecessarySourceImports | commands/UnnecessarySourceImports | GHC's words |
| 29235 | DriverDuplicatedModuleDeclaration | commands/DuplicatedModuleDeclaration | GHC's words |
| 82272 | DriverModuleNotFound | commands/ModuleNotFound | GHC's words |
| 28623 | DriverFileModuleNameMismatch | builds/ModuleNameWrong, commands/FileModuleNameMismatch, +1 | GHC's words |
| 66004 | DriverUnexpectedSignature | commands/Signature | left to GHC |
| 49196 | DriverFileNotFound | commands/FileNotFound | GHC's words |
| 77799 | DriverStaticPointersNotSupported | commands/StaticPointersInExpression | left to GHC |
| 19971 | DriverBackpackModuleNotFound |  | – |
| 56147 | DriverUserDefinedRuleIgnored | safe/UserDefinedRuleIgnored | GHC's words |
| 70172 | DriverMixedSafetyImport | MixedImports | GHC's words |
| 37141 | DriverCannotLoadInterfaceFile |  | – |
| 58656 | DriverInferredSafeModule | safe/InferredSafeModule, safe/PackageTrustIgnoredOption | GHC's words |
| 19244 | DriverMarkedTrustworthyButInferredSafe | safe/MarkedTrustworthyButInferredSafe | GHC's words |
| 82658 | DriverInferredSafeImport | safe/InferredSafeImport | GHC's words |
| 44360 | DriverCannotImportUnsafeModule | SafeImports | GHC's words |
| 29747 | DriverMissingSafeHaskellMode | safe/MissingSafeHaskellMode | GHC's words |
| 08674 | DriverPackageNotTrusted | safe/PackageNotTrusted | GHC's words |
| 75165 | DriverCannotImportFromUntrustedPackage | safe/PackageTrusted, safe/UnsafeForPackage, +1 | GHC's words |
| 95379 | DriverRedirectedNoMain | builds/MainInOtherModule, commands/RedirectedNoMain | GHC's words |
| 03271 | DriverHomePackagesNotClosed | commands/HomePackagesNotClosed | left to GHC |
| 74335 | DriverInconsistentDynFlags | commands/InconsistentDynFlags, commands/FlagWarnings | GHC's words |
| 98887 | DriverSafeHaskellIgnoredExtension | SafeImports, foreign/SafeHaskellMustBeInIO, +6 | GHC's words |
| 83552 | DriverPackageTrustIgnored | safe/PackageTrustIgnored, safe/PackageTrustIgnoredOption | GHC's words |
| 93741 | DriverUnrecognisedFlag | builds/OptionUnknown, builds/OptionUnknownInPragma, +5 | other words in one test |
| 53692 | DriverDeprecatedFlag | WerrorEarly, commands/FlagValues, +7 | GHC's words |

### Constraint solver

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 97739 | BadTelescope | TelescopesInTypes, Telescopes | GHC's words |
| 64725 | UserTypeError | Custom | GHC's words |
| 22250 | UnsatisfiableError | Custom | GHC's words |
| 88464 | ReportHoleError | ArrowSuggestion, BranchSuggestion, +57 | GHC's words, one test left to GHC |
| 55287 | FixedRuntimeRepError | RepPoly, RepresentationOrder | GHC's words |
| 06200 | BlockedEquality |  | – |
| 81325 | ExpectingMoreArguments |  | – |
| 91416 | UnboundImplicitParams | Implicit | GHC's words |
| 78125 | AmbiguityPreventsSolvingCt |  | – |
| 39999 | CannotResolveInstance | Ambiguous, DerivingFields, +24 | other words in one test |
| 43085 | OverlappingInstances | Overlap, builds/InstanceTwice, +3 | other words in one test |
| 36705 | UnsafeOverlap | solver/UnsafeOverlap | GHC's words |
| 18872 | BasicMismatch | Coerce, Fields, +12 | GHC's words |
| 89223 | KindMismatch |  | – |
| 83865 | TypeEqMismatch | Argument, Arity, +110 | other words in one test |
| 05617 | CouldNotDeduce | types/IllegalWildcardNamedConstraint, KindSynonymsInValues, +1 | GHC's words |
| 91028 | CannotUnifyWithPolytype | splices/TypedTHWithPolyType, PolytypeArguments | GHC's words |
| 27958 | OccursCheck | solver/OccursCheck | GHC's words |
| 46956 | SkolemEscape | solver/TwoSkolemsEscape, GadtPatterns, +1 | GHC's words |
| 25897 | DifferentTyVars | LinearPragma2, Untouchable, +36 | GHC's words, one test left to GHC |
| 10283 | RepresentationalEq | solver/RepresentationalEq | GHC's words |

### Renamer and type checker

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 40404 | TcRnSolverDepthError | TooDeep | GHC's words |
| 30606 | TcRnRedundantConstraints | solver/RedundantConstraints | GHC's words |
| 40564 | TcRnInaccessibleCode | solver/InaccessibleCode | GHC's words |
| 28129 | TcRnInaccessibleCoAxBranch | solver/InaccessibleCoAxBranch | GHC's words |
| 18478 | TcRnTypeDoesNotHaveFixedRuntimeRep | types/TypeDoesNotHaveFixedRuntimeRep | GHC's words |
| 00846 | TcRnImplicitLift | solver/ImplicitLift | GHC's words |
| 61367 | TcRnUnusedPatternBinds | warnings/UnusedPatternBinds | GHC's words |
| 75356 | TcRnDodgyExports | names/DodgyExportClass, names/DodgyExportSynonym, +1 | GHC's words |
| 77037 | TcRnMissingImportList | warnings/MissingImportList | GHC's words |
| 01687 | TcRnUnsafeDueToPlugin |  | – |
| 84170 | TcRnModMissingRealSrcSpan |  | – |
| 44188 | TcRnIdNotExportedFromModuleSig |  | – |
| 50058 | TcRnIdNotExportedFromLocalSig |  | – |
| 63397 | TcRnShadowedName | warnings/ShadowedName, everyday/WarnAll | GHC's words |
| 53573 | TcRnInvalidWarningCategory | Rules2, Rules | GHC's words |
| 00711 | TcRnDuplicateWarningDecls | Rules2, Rules | GHC's words |
| 95822 | TcRnSimplifierTooManyIterations | solver/SimplifierTooManyIterations | left to GHC |
| 82077 | TcRnIllegalPatSynDecl | types/IllegalPatSynDecl | GHC's words |
| 15172 | TcRnLinearPatSyn | types/LinearPatSyn | GHC's words |
| 20825 | TcRnEmptyRecordUpdate | RecordEmpty | GHC's words |
| 44287 | TcRnIllegalFieldPunning | Extensions2, Extensions | GHC's words |
| 37132 | TcRnIllegalWildcardsInRecord | RecordFields | GHC's words |
| 65507 | TcRnIllegalWildcardInType | types/IllegalWildcardInConstraint, types/IllegalWildcardNotLast, +4 | GHC's words |
| 85524 | TcRnDuplicateFieldName | RecordTwice, RecordFields, +1 | GHC's words |
| 22406 | TcRnIllegalViewPattern | everyday/ExtensionsOffViews, Extensions | GHC's words |
| 17268 | TcRnCharLiteralOutOfRange |  | – |
| 47217 | TcRnIllegalWildcardsInConstructor | RecordFields, RecordFieldsWild | GHC's words |
| 66649 | TcRnIgnoringAnnotations |  | – |
| 68934 | TcRnAnnotationInSafeHaskell | warnings/AnnotationInSafeHaskell | GHC's words |
| 95781 | TcRnInvalidTypeApplication | TypeVariables | GHC's words |
| 36495 | TcRnTagToEnumMissingValArg | types/TagToEnumMissingValArg, TagToEnum | GHC's words |
| 08522 | TcRnTagToEnumUnspecifiedResTy | types/TagToEnumUnspecifiedResTy, TagToEnum | GHC's words |
| 49356 | TcRnTagToEnumResTyNotAnEnum | types/TagToEnumResTyNotAnEnum, TagToEnum | GHC's words |
| 96189 | TcRnTagToEnumResTyTypeData | types/TagToEnumResTyTypeData | GHC's words |
| 55868 | TcRnArrowIfThenElsePredDependsOnResultTy |  | – |
| 58195 | TcRnIllegalHsBootOrSigDecl | boot/IllegalHsBootDecl, boot/IllegalHsBootDefault, +4 | GHC's words |
| 72489 | TcRnRecursivePatternSynonym | PatternSynonymCycle | GHC's words |
| 88793 | TcRnPartialTypeSigTyVarMismatch | types/PartialTypeSigTyVarMismatch, PartialVariables | GHC's words |
| 94185 | TcRnPartialTypeSigBadQuantifier | types/PartialTypeSigBadQuantifier | GHC's words |
| 38417 | TcRnMissingSignature | warnings/MissingKindSig, warnings/MissingKindSigCusk, +14 | GHC's words |
| 64414 | TcRnPolymorphicBinderMissingSig | warnings/PolymorphicBinderMissingSig, warnings/UnknownTypesShown, +1 | GHC's words |
| 16675 | TcRnOverloadedSig | OverloadedRestricted | GHC's words |
| 69012 | TcRnTupleConstraintInst | types/TupleConstraintInst | GHC's words |
| 47403 | TcRnUserTypeError | types/UserTypeError | GHC's words |
| 01259 | TcRnConstraintInKind | types/ConstraintInKind | GHC's words |
| 19590 | TcRnUnboxedTupleOrSumTypeFuncArg | types/UnboxedTupleOrSumTypeFuncArg | GHC's words |
| 13218 | TcRnLinearFuncInKind | types/LinearFuncInKind | GHC's words |
| 31147 | TcRnForAllEscapeError | types/ForAllEscapeError | GHC's words |
| 51580 | TcRnVDQInTermType | types/VDQInTermType | GHC's words |
| 02550 | TcRnBadQuantPredHead | families/AssociatedInRefusedClass, types/BadQuantPredHead | GHC's words |
| 77539 | TcRnIllegalTupleConstraint | types/IllegalTupleConstraint | GHC's words |
| 80003 | TcRnNonTypeVarArgInConstraint | types/NonTypeVarArgInConstraint | GHC's words |
| 75863 | TcRnIllegalImplicitParam | types/IllegalImplicitParam, types/IllegalImplicitParamInstance | GHC's words |
| 75844 | TcRnIllegalConstraintSynonymOfKind | types/IllegalConstraintSynonymOfKind | GHC's words |
| 45474 | TcRnOversaturatedVisibleKindArg | types/OversaturatedVisibleKindArg | GHC's words |
| 91510 | TcRnForAllRankErr | Impredicative, everyday/RankN, +2 | GHC's words |
| 55524 | TcRnMonomorphicBindings | warnings/MonomorphicBindings | GHC's words |
| 90177 | TcRnOrphanInstance | warnings/OrphanFamilyInstance, warnings/OrphanInstance, +1 | GHC's words |
| 46208 | TcRnFunDepConflict | FunDepConflict, everyday/FunctionalDeps | GHC's words |
| 59692 | TcRnDupInstanceDecls | DuplicateInstances | GHC's words |
| 34447 | TcRnConflictingFamInstDecls | families/ConflictBetweenImports, families/ConflictWithImport, +3 | GHC's words |
| 05175 | TcRnFamInstNotInjective | Injectivity | GHC's words |
| 55666 | TcRnBangOnUnliftedType | types/BangOnUnliftedType | GHC's words |
| 71444 | TcRnLazyBangOnUnliftedType | types/LazyBangOnUnliftedType | GHC's words |
| 99565 | TcRnMultipleDefaultDeclarations | DefaultTwice | GHC's words |
| 88933 | TcRnBadDefaultType | DefaultExtended, DefaultTypes | GHC's words |
| 66775 | TcRnPatSynBundledWithNonDataCon | names/PatSynBundledWithNonDataCon | GHC's words |
| 66025 | TcRnPatSynBundledWithWrongType | names/PatSynBundledWithWrongType, Exports1 | GHC's words |
| 51876 | TcRnDupeModuleExport | names/DupeModuleExport | GHC's words |
| 90973 | TcRnExportedModNotImported | Exports1 | GHC's words |
| 64649 | TcRnNullExportedModule | names/NullExportedModule | GHC's words |
| 85401 | TcRnMissingExportList | names/MissingExportList | GHC's words |
| 94558 | TcRnExportHiddenComponents |  | – |
| 47854 | TcRnDuplicateExport | names/DuplicateExport, names/IncompleteExportWarnings, +1 | GHC's words |
| 88993 | TcRnExportedParentChildMismatch | ExportOtherParent, names/ParentsOfFieldTwins, +1 | GHC's words |
| 69158 | TcRnConflictingExports | Exports2 | GHC's words |
| 97219 | TcRnDuplicateFieldExport | names/DuplicateFieldExport | GHC's words |
| 56428 | TcRnAmbiguousFieldInUpdate | names/AmbiguousFieldInUpdate | GHC's words |
| 02256 | TcRnAmbiguousRecordUpdate | names/AmbiguousRecordUpdate | GHC's words |
| 20125 | TcRnMissingFields | warnings/MissingFields, everyday/Wildcards, +2 | GHC's words |
| 63055 | TcRnFieldUpdateInvalidType |  | – |
| 95909 | TcRnMissingStrictFields | MissingStrictFields | GHC's words |
| 88431 | TcRnStaticFormNotClosed | StaticForms | GHC's words |
| 23800 | TcRnIllegalStaticExpression | splices/IllegalStaticExpression | GHC's words |
| 90584 | TcRnUselessTypeable | warnings/UselessTypeable | GHC's words |
| 20042 | TcRnDerivingDefaults | warnings/DerivingDefaults | GHC's words |
| 73993 | TcRnNonUnaryTypeclassConstraint | DerivingShapes | GHC's words |
| 60661 | TcRnPartialTypeSignatures | types/PartialTypeSignaturesInDeriving | GHC's words |
| 87005 | TcRnLazyGADTPattern | types/LazyGADTPattern | GHC's words |
| 64525 | TcRnArrowProcGADTPattern | arrows/ArrowProcGADTPattern | GHC's words |
| 64088 | TcRnForallIdentifier | warnings/ForallIdentifier | GHC's words |
| 12003 | TcRnTypeEqualityOutOfScope | warnings/TypeEqualityOutOfScope | GHC's words |
| 58520 | TcRnTypeEqualityRequiresOperators | warnings/TypeEqualityRequiresOperators | GHC's words |
| 62547 | TcRnIllegalTypeOperator | Extensions | GHC's words |
| 58008 | TcRnGADTMonoLocalBinds | warnings/GADTMonoLocalBinds | GHC's words |
| 31891 | TcRnIncorrectNameSpace | TypeAsConstructor | GHC's words |
| 65945 | TcRnNoRebindableSyntaxRecordDot | names/NoRebindableSyntaxRecordDot | left to GHC |
| 57365 | TcRnNoFieldPunsRecordDot | names/NoFieldPunsRecordDot | left to GHC |
| 81232 | TcRnListComprehensionDuplicateBinding | Statements | GHC's words |
| 55814 | TcRnLastStmtNotExpr | everyday/DoWithoutLast, Statements2, +1 | GHC's words |
| 42026 | TcRnUnexpectedStatementInContext | Statements2 | GHC's words |
| 95880 | TcRnSectionWithoutParentheses | names/SectionWithoutParentheses | GHC's words |
| 50730 | TcRnIllegalImplicitParameterBindings | Statements | GHC's words |
| 59155 | TcRnIllegalTupleSection | Extensions2, Extensions | GHC's words |
| 37479 | TcRnTermNameInType | names/TermNameInType | GHC's words |
| 12875 | TcRnUnexpectedKindVar | types/UnexpectedKindVar | GHC's words |
| 93632 | TcRnNegativeNumTypeLiteral | types/NegativeNumTypeLiteral | GHC's words |
| 54180 | TcRnUnusedQuantifiedTypeVar | warnings/UnusedQuantifiedTypeVar, everyday/WarnUnused | GHC's words |
| 65490 | TcRnMissingRoleAnnotation | warnings/MissingRoleAnnotation | GHC's words |
| 49957 | TcRnUntickedPromotedThing | warnings/UntickedPromotedThing | GHC's words |
| 39716 | TcRnIllegalBuiltinSyntax | names/IllegalBuiltinSyntax | GHC's words |
| 18042 | TcRnWarnDefaulting | warnings/WarnDefaulting, commands/MakeWarnings, +3 | GHC's words |
| 49692 | TcRnForeignImportPrimExtNotSet | ForeignConventions | GHC's words |
| 26133 | TcRnForeignImportPrimSafeAnn | foreign/ForeignImportPrimSafeAnn | GHC's words |
| 76251 | TcRnForeignFunctionImportAsValue | foreign/ForeignFunctionImportAsValue | GHC's words |
| 57989 | TcRnFunPtrImportWithoutAmpersand | foreign/FunPtrImportWithoutAmpersand | GHC's words |
| 03355 | TcRnIllegalForeignDeclBackend |  | – |
| 01245 | TcRnUnsupportedCallConv | foreign/ExportPrim, foreign/StdCall, +1 | GHC's words |
| 95774 | TcRnInvalidCIdentifier | foreign/InvalidCIdentifier | GHC's words |
| 01570 | TcRnExpectedValueId |  | – |
| 55876 | TcRnRecSelectorEscapedTyVar | types/RecSelectorEscapedTyVar, everyday/Existential | GHC's words |
| 16444 | TcRnPatSynNotBidirectional | PatternSynonymArity, PatternSynonyms, +1 | GHC's words |
| 11913 | TcRnIllegalDerivingItem | DerivingShapes | GHC's words |
| 18932 | TcRnUnexpectedAnnotation | types/UnexpectedAnnotation, types/UnexpectedAnnotationLazy | GHC's words |
| 89246 | TcRnIllegalRecordSyntax | Sigs | GHC's words |
| 20967 | TcRnInvalidVisibleKindArgument | types/InvalidVisibleKindArgument | GHC's words |
| 05989 | TcRnTooManyBinders | types/TooManyBinders | GHC's words |
| 17370 | TcRnDifferentNamesForTyVar | types/DifferentNamesForTyVar | GHC's words |
| 59738 | TcRnDisconnectedTyVar | types/DisconnectedTyVar | GHC's words |
| 55233 | TcRnInvalidReturnKind | types/InvalidReturnKind, types/InvalidReturnKindFamily, +1 | GHC's words |
| 80768 | TcRnClassKindNotConstraint | types/ClassKindNotConstraint | GHC's words |
| 91938 | TcRnMatchesHaveDiffNumArgs | DifferentArities, everyday/Lambdas | GHC's words |
| 46131 | TcRnCannotBindScopedTyVarInPatSig | types/CannotBindScopedTyVarInPatSig | GHC's words |
| 48361 | TcRnCannotBindTyVarsInPatBind | types/CannotBindTyVarsInPatBind | GHC's words |
| 01629 | TcRnTooManyTyArgsInConPattern | types/TooManyTyArgsInConPattern | GHC's words |
| 96665 | TcRnMultipleInlinePragmas |  | – |
| 88293 | TcRnUnexpectedPragmas |  | – |
| 35827 | TcRnNonOverloadedSpecialisePragma | solver/NonOverloadedSpecialisePragma | GHC's words |
| 85337 | TcRnSpecialiseNotVisible | warnings/SpecialiseNotVisible | GHC's words |
| 92878 | TcRnDifferentExportWarnings | names/DifferentExportWarnings | GHC's words |
| 94721 | TcRnIncompleteExportWarnings | names/IncompleteExportWarnings | GHC's words |
| 50649 | TcRnIllegalTypeOperatorDecl | Extensions2, Extensions | GHC's words |
| 69710 | TcRnBindVarAlreadyInScope | types/BindVarAlreadyInScope | GHC's words |
| 92957 | TcRnBindMultipleVariables | types/BindMultipleVariables | GHC's words |
| 64861 | TcRnIllegalKind | types/IllegalKind | GHC's words |
| 74097 | TcRnUnexpectedPatSigType | Extensions | GHC's words |
| 91382 | TcRnIllegalKindSignature |  | – |
| 68567 | TcRnDataKindsError | NoDataKinds, everyday/Applications, +2 | GHC's words |
| 93006 | TcRnIllegalHsigDefaultMethods |  | – |
| 93007 | TcRnHsigFixityMismatch |  | – |
| 93010 | TcRnHsigNoIface |  | – |
| 93011 | TcRnHsigMissingModuleExport |  | – |
| 59794 | TcRnBadGenericMethod | types/BadGenericMethod | GHC's words |
| 13511 | TcRnWarningMinimalDefIncomplete | warnings/WarningMinimalDefIncomplete | GHC's words |
| 28587 | TcRnDefaultMethodForPragmaLacksBinding | warnings/DefaultMethodForPragmaLacksBinding | GHC's words |
| 72520 | TcRnIgnoreSpecialisePragmaOnDefMethod |  | – |
| 46284 | TcRnBadMethodErr | splices/BadMethodErr | GHC's words |
| 15013 | TcRnIllegalTypeData | types/IllegalTypeData | GHC's words |
| 67297 | TcRnTypeDataForbids | types/TypeDataForbidsDeriving, types/TypeDataForbidsLabels, +2 | GHC's words |
| 52243 | TcRnInterfaceLookupError |  | – |
| 06201 | TcRnUnsatisfiedMinimalDef | warnings/UnsatisfiedMinimalDef | GHC's words |
| 06202 | TcRnMisplacedInstSig | InstanceSignatures | GHC's words |
| 54201 | TcRnCapturedTermName | warnings/CapturedTermName | GHC's words |
| 58805 | TcRnBindingOfExistingName | ConstraintTuple | GHC's words |
| 50419 | TcRnMultipleFixityDecls | Repeated, RepeatedLater | GHC's words |
| 41507 | TcRnIllegalPatternSynonymDecl | splices/IllegalPatternSynonymDecl | GHC's words |
| 69248 | TcRnIllegalClassBinding | types/IllegalClassBinding | GHC's words |
| 93961 | TcRnOrphanCompletePragma | types/OrphanCompletePragma | GHC's words |
| 48010 | TcRnEmptyCase | parser/EmptyCases, Extensions | GHC's words |
| 59119 | TcRnNonStdGuards | warnings/NonStdGuards | GHC's words |
| 31744 | TcRnDuplicateSigDecl | RepeatedLater | GHC's words |
| 87866 | TcRnMisplacedSigDecl | types/MisplacedSpecialiseInClass, Rules2, +1 | GHC's words |
| 40700 | TcRnUnexpectedDefaultSig | types/UnexpectedDefaultSig | GHC's words |
| 85346 | TcRnDuplicateMinimalSig | types/DuplicateMinimalSig | GHC's words |
| 36038 | TcRnLoopySuperclassSolve | warnings/LoopySuperclassSolve | GHC's words |
| 95159 | TcRnUnexpectedStandaloneDerivingDecl | types/UnexpectedStandaloneDerivingDecl | GHC's words |
| 65669 | TcRnUnusedVariableInRuleDecl | warnings/RuleBindersNotOnLHS, Rules | GHC's words |
| 45906 | TcRnUnexpectedStandaloneKindSig | types/UnexpectedStandaloneKindSig | GHC's words |
| 63294 | TcRnIllegalRuleLhs | names/IllegalRuleLhs, Rules2, +1 | GHC's words |
| 97170 | TcRnDuplicateRoleAnnot | Sigs | GHC's words |
| 43371 | TcRnDuplicateKindSig | Sigs | GHC's words |
| 87139 | TcRnIllegalDerivStrategy | deriving/IllegalDerivStrategy, deriving/IllegalDerivStrategyVia, +2 | GHC's words |
| 30281 | TcRnIllegalMultipleDerivClauses | Heads | GHC's words |
| 55631 | TcRnNoDerivStratSpecified | deriving/NoDerivStratSpecified, everyday/WarnFields | GHC's words |
| 18403 | TcRnStupidThetaInGadt | ContextOnGadt, splices/GADTDataContext, +1 | GHC's words |
| 99412 | TcRnShadowedTyVarNameInFamResult | Families1 | GHC's words |
| 88333 | TcRnIncorrectTyVarOnLhsOfInjCond | Families1 | GHC's words |
| 48254 | TcRnUnknownTyVarsOnRhsOfInjCond | Families1 | GHC's words |
| 28914 | TcRnBadlyStaged | splices/BadlyStaged | GHC's words |
| 18157 | TcRnStageRestriction | everyday/SpliceUse, splices/StageRestriction, +2 | GHC's words |
| 10969 | TcRnTyThingUsedWrong | splices/TyThingUsedWrong | GHC's words |
| 79924 | TcRnCannotDefaultKindVar | types/CannotDefaultKindVar | GHC's words |
| 16220 | TcRnUninferrableTyVar | types/UninferrableTyVar | GHC's words |
| 71451 | TcRnSkolemEscape | types/SkolemEscape | GHC's words |
| 88986 | TcRnPatSynEscapedCoercion | types/PatSynEscapedCoercion | other words in one test |
| 33973 | TcRnPatSynExistentialInResult | types/PatSynExistentialInResult | GHC's words |
| 18365 | TcRnPatSynArityMismatch | PatternSynonymArity | GHC's words |
| 43991 | TcRnTyFamDepsDisabled | types/TyFamDepsDisabled | GHC's words |
| 60012 | TcRnAbstractClosedTyFamDecl | types/AbstractClosedTyFamDecl | GHC's words |
| 82712 | TcRnPartialFieldSelector | warnings/PartialFieldSelector, everyday/WarnFields | GHC's words |
| 29210 | TcRnSuperclassCycle | types/SuperclassCycle, types/SuperclassCycleFamily, +1 | GHC's words |
| 72771 | TcRnDefaultSigMismatch | DefaultSignatures | GHC's words |
| 44012 | TcRnTyFamResultDisabled | types/TyFamResultDisabled | GHC's words |
| 31004 | TcRnCommonFieldResultTypeMismatch | types/CommonFieldResultTypeMismatch | GHC's words |
| 91827 | TcRnCommonFieldTypeMismatch | FieldTypes | GHC's words |
| 45219 | TcRnDataConParentTypeMismatch | types/DataConParentTypeMismatch | GHC's words |
| 23894 | TcRnGADTsDisabled | NeedsGadts, everyday/ExtensionsOffGadt | GHC's words |
| 25709 | TcRnExistentialQuantificationDisabled | BootRoles, NeedsGadts, +1 | GHC's words |
| 61072 | TcRnGADTDataContext |  | – |
| 16409 | TcRnMultipleConForNewtype |  | – |
| 49378 | TcRnKindSignaturesDisabled | NeedsKinds, everyday/ExtensionsOffKind, +1 | GHC's words |
| 32478 | TcRnEmptyDataDeclsDisabled | types/EmptyDataDeclsDisabled | GHC's words |
| 29178 | TcRnRoleMismatch | RoleAnnotations | GHC's words |
| 54298 | TcRnRoleCountMismatch | RoleAnnotations | GHC's words |
| 77192 | TcRnIllegalRoleAnnotation | RoleAnnotations | GHC's words |
| 17779 | TcRnRoleAnnotationsDisabled | RoleAnnotationsOff | GHC's words |
| 18273 | TcRnIncoherentRoles | RoleAnnotations | GHC's words |
| 97522 | TcRnTypeSynonymCycle | Cycles | GHC's words |
| 43281 | TcRnSelfImport | names/SelfImport | GHC's words |
| 16029 | TcRnNoExplicitImportList | warnings/NoExplicitImportList | GHC's words |
| 26971 | TcRnSafeImportsDisabled | safe/SafeImportsDisabled | GHC's words |
| 15328 | TcRnDeprecatedModule | warnings/DeprecatedModule | GHC's words |
| 82347 | TcRnCompatUnqualifiedImport | warnings/CompatUnqualifiedImport, warnings/WarningGroups | GHC's words |
| 54478 | TcRnRedundantSourceImport | interfaces/RedundantSourceImport | GHC's words |
| 29916 | TcRnDuplicateDecls | everyday/Duplicates, RecordTwice, +1 | GHC's words |
| 10032 | TcRnPackageImportsDisabled | ImportPackage | GHC's words |
| 78448 | TcRnIllegalDataCon | splices/IllegalDataConstructorName | GHC's words |
| 71492 | TcRnNestedForallsContexts | InstanceContextInside, InstanceForallInside, +4 | GHC's words |
| 15932 | TcRnRedundantRecordWildcard | warnings/RedundantRecordWildcard | GHC's words |
| 83475 | TcRnUnusedRecordWildcard | warnings/UnusedRecordWildcard, everyday/Wildcards | GHC's words |
| 40910 | TcRnUnusedName | everyday/WarnDeprecated, warnings/UnusedTypePattern, +14 | GHC's words |
| 28329 | TcRnQualifiedBinder | names/QualifiedBinder | GHC's words |
| 53822 | TcRnInvalidRecordField | everyday/RecordDots, RecordFieldsWild | GHC's words |
| 94803 | TcRnTupleTooLarge | types/TupleTooLarge | GHC's words |
| 89347 | TcRnCTupleTooLarge | types/CTupleTooLarge | GHC's words |
| 54832 | TcRnIllegalInferredTyVars | types/IllegalInferredTyVars | GHC's words |
| 87543 | TcRnAmbiguousName | BootFieldClash, ScopeAmbiguous, +6 | other words in one test |
| 10498 | TcRnBindingNameConflict | RepeatedLater | GHC's words |
| 50928 | NonCanonicalMonoid | warnings/NonCanonicalMonoid | GHC's words |
| 22705 | NonCanonicalMonad | warnings/NonCanonicalMonad, everyday/WarnOrphans | GHC's words |
| 20540 | TcRnImplicitImportOfPrelude | warnings/ImplicitImportOfPrelude | GHC's words |
| 67120 | TcRnMissingMain | MainMissing, MainNoHeader, +5 | GHC's words |
| 17999 | TcRnGhciUnliftedBind |  | – |
| 44990 | TcRnGhciMonadLookupFail |  | – |
| 27346 | TcRnArityMismatch | PatternArguments, MethodArguments, +4 | GHC's words |
| 62412 | TcRnSimplifiableConstraint | warnings/SimplifiableConstraint | GHC's words |
| 77343 | TcRnIllegalQuasiQuotes |  | – |
| 16382 | TcRnImplicitRhsQuantification | warnings/ImplicitRhsQuantification | GHC's words |
| 87279 | TcRnBadTyConTelescope | types/BadTyConTelescope, types/TelescopeSpecified | GHC's words |
| 22979 | TcRnPatersonCondFailure | PatersonConditions, everyday/Constraints, +4 | GHC's words |
| 69797 | TcRnDeprecatedInvisTyArgInConPat | warnings/DeprecatedInvisTyArgInConPat | GHC's words |
| 23482 | TypeApplication | Extensions | GHC's words |
| 17916 | TypeApplicationInPattern | types/TypeApplicationInPattern | GHC's words |
| 69317 | PatSynNotInvertible | PatternSynonyms | GHC's words |
| 28572 | PatSynUnboundVar | names/PatSynUnboundVar | GHC's words |
| 81601 | LazyFieldsDisabled | types/LazyFieldsDisabled | GHC's words |
| 10107 | UnpackWithoutStrictness | warnings/UnpackWithoutStrictness | GHC's words |
| 40091 | BackpackUnpackAbstractType | warnings/UnpackAbstractType | GHC's words |
| 22221 | TyVarRoleMismatch |  | – |
| 99991 | TyVarMissingInEnv |  | – |
| 92834 | BadCoercionRole |  | – |
| 28349 | MultiParamDisabled | ClassesHaskell98, ClassesHaskell98b, +1 | GHC's words |
| 15708 | FunDepsDisabled | FunDepsOff | GHC's words |
| 25079 | ConstrainedClassMethodsDisabled | ConstrainedMethod | GHC's words |
| 39191 | TyFamsDisabledFamily | NeedsTypeFamilies | GHC's words |
| 06206 | TyFamsDisabledInstance | NeedsTypeFamilies | GHC's words |
| 88747 | TcRnPrecedenceParsingError | everyday/Operators, Operators | GHC's words |
| 46878 | TcRnSectionPrecedenceError | Operators | GHC's words |
| 93008 | HsigShapeSortMismatch |  | – |
| 93009 | HsigShapeNotUnifiable |  | – |
| 58589 | TcRnIllegalInvisTyVarBndr | types/IllegalInvisTyVarBndr | GHC's words |
| 57916 | TcRnInvalidInvisTyVarBndr | types/InvalidInvisTyVarBndr | GHC's words |
| 92337 | TcRnInvisBndrWithoutSig | types/InvisBndrWithoutSig | GHC's words |
| 23517 | DoesNotHaveSingleField | WrongNewtypes | GHC's words |
| 38291 | IsNonLinear | LinearNewtype | GHC's words |
| 89498 | IsGADT | WrongNewtypes | GHC's words |
| 17440 | HasConstructorContext | WrongNewtypes | GHC's words |
| 07525 | HasExistentialTyVar | WrongNewtypes | GHC's words |
| 04049 | HasStrictnessAnnotation | WrongNewtypes | GHC's words |
| 14392 | NoConstructorHasAllFields | everyday/RecordConstructors, RecordDuplicate, +2 | GHC's words |
| 99339 | MultiplePossibleParents | AmbiguousUpdate | GHC's words |
| 33238 | InvalidTyConParent | AmbiguousUpdate | GHC's words |
| 61689 | BadImportNotExported | Exports3, ImportHiding, +10 | GHC's words |
| 35373 | BadImportAvailDataCon | names/BadImportAvailDataCon, ImportItems, +2 | GHC's words |
| 10237 | BadImportNotExportedSubordinates | ImportChildren, names/BadImportNotExported, +2 | GHC's words |
| 56449 | BadImportAvailTyCon | ImportKinds | GHC's words |
| 12112 | BadImportAvailVar | names/BadImportAvailVar | GHC's words |
| 63394 | WarningTxt | warnings/WarningTxt, warnings/DeprecatedModule | GHC's words |
| 68441 | DeprecatedTxt | warnings/DeprecatedTxt, warnings/PragmaWarningReexported, +1 | GHC's words |
| 99623 | DodgyImportsEmptyParent | names/DodgyImportsEmptyParent | GHC's words |
| 48795 | ImportLookupQualified | ImportQualified | GHC's words |
| 14752 | ImportLookupIllegal | names/ImportLookupIllegal | GHC's words |
| 92057 | ImportLookupAmbiguous |  | – |
| 66111 | UnusedImportNone | builds/WarningsAreErrors, commands/UnnecessarySourceImports, +16 | GHC's words |
| 38856 | UnusedImportSome | warnings/UnusedImportFieldTwins, warnings/UnusedImportSome, +2 | GHC's words |
| 73138 | IllegalFamilyApplicationInInstance | InstanceHeads2021 | GHC's words |
| 97044 | IllegalSpecialClassInstance | InstanceHeads2021, DerivingStandalone | GHC's words |
| 21572 | IllegalInstanceFailsCoverageCondition | CoverageCondition | GHC's words |
| 51758 | InstHeadAbstractClass | types/InstHeadAbstractClass | GHC's words |
| 53946 | InstHeadNonClass | types/InstanceOfSynonym | GHC's words |
| 93557 | InstHeadTySynArgs | InstanceHeads, everyday/Instances | GHC's words |
| 48406 | InstHeadNonTyVarArgs | InstanceHeads, everyday/Instances | GHC's words |
| 91901 | InstHeadMultiParam | types/InstHeadMultiParam | GHC's words |
| 88994 | IllegalHasFieldInstanceNotATyCon | types/IllegalHasFieldInstanceNotATyCon, HandWrittenGeneric | GHC's words |
| 70743 | IllegalHasFieldInstanceFamilyTyCon | types/IllegalHasFieldInstanceFamilyTyCon | GHC's words |
| 43406 | IllegalHasFieldInstanceTyConHasFields | types/IllegalHasFieldInstanceTyConHasFields | GHC's words |
| 30836 | IllegalHasFieldInstanceTyConHasField | types/IllegalHasFieldInstanceTyConHasField, HandWrittenGeneric | GHC's words |
| 06204 | NotAFamilyTyCon | FamilyInstances | GHC's words |
| 06207 | NotAnOpenFamilyTyCon | FamilyInstances | GHC's words |
| 52347 | FamilyCategoryMismatch | FamilyInstances | GHC's words |
| 12985 | FamilyArityMismatch | FamilyInstances | GHC's words |
| 88221 | TyFamNameMismatch | families/TyFamNameMismatch | GHC's words |
| 53634 | FamInstRHSOutOfScopeTyVars | families/FamInstRHSOutOfScopeTyVarsInInstance | GHC's words |
| 30337 | FamInstLHSUnusedBoundTyVars | families/FamInstLHSUnusedBoundTyVars, families/FamInstLHSUnusedForall | GHC's words |
| 08585 | AssocInstanceMissing | families/AssocInstanceMissing | GHC's words |
| 06205 | AssocInstanceNotInAClass | ConflictingFamilies, AssociatedTypes2 | GHC's words |
| 38351 | AssocNotInThisClass | splices/AssocNotInThisClass | GHC's words |
| 55912 | AssocNoClassTyVar | AssociatedTypes2 | GHC's words |
| 95424 | AssocTyVarsDontMatch | AssociatedTypes3, AssociatedDataIndex, +1 | GHC's words |
| 78822 | AssocDefaultNotAssoc | splices/AssocDefaultNotAssoc | GHC's words |
| 59128 | AssocMultipleDefaults | families/AssocMultipleDefaults | GHC's words |
| 41522 | AssocDefaultNonTyVarArg | AssociatedDefaults, families/AssocDefaultDuplicateTyVarsKinds, +1 | GHC's words |
| 48178 | AssocDefaultDuplicateTyVars | families/AssocDefaultDuplicateTyVars | GHC's words |
| 10372 | LookupInstErrNotExact |  | – |
| 10373 | LookupInstErrFlexiVar |  | – |
| 10374 | LookupInstErrNotFound |  | – |
| 41242 | EmptyStmtsGroupInParallelComp | splices/EmptyStmtsGroupInParallelComp | GHC's words |
| 92693 | EmptyStmtsGroupInTransformListComp | names/EmptyStmtsGroupInTransformListComp | GHC's words |
| 82311 | EmptyStmtsGroupInDoNotation | Statements | GHC's words |
| 19442 | EmptyStmtsGroupInArrowNotation | Statements2 | GHC's words |
| 52083 | ZonkerCannotDefaultConcrete | types/ZonkerCannotDefaultConcrete | left to GHC |
| 86934 | ClassPE | types/ClassPE | GHC's words |
| 85413 | TyConPE | RecursivePromotion | GHC's words |
| 70349 | PatSynPE | types/PatSynPE | GHC's words |
| 64578 | FamDataConPE | types/FamDataConPE | GHC's words |
| 28374 | ConstrainedDataConPE | types/ConstrainedDataConPE | GHC's words |
| 56753 | RecDataConPE | types/RecDataConPE | GHC's words |
| 71015 | NoDataKindsDC | types/NoDataKindsDC | GHC's words |
| 45510 | TermVariablePE | Unpromotable | GHC's words |
| 47557 | TypeVariablePE | types/TypeVariablePE | GHC's words |

### Template Haskell

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 55017 | IllegalOccName | splices/IllegalOccName, splices/IllegalOccNameVariable | GHC's words |
| 68444 | SumAltArityExceeded | splices/SumAltArityExceeded | GHC's words |
| 63966 | IllegalSumAlt | splices/IllegalSumAlt | GHC's words |
| 97721 | IllegalSumArity | splices/IllegalSumArity | GHC's words |
| 28709 | MalformedType | splices/MalformedType, splices/TypesShown | GHC's words |
| 47373 | IllegalLastStatement | splices/IllegalLastStatement, splices/IllegalLastStatementInComprehension | GHC's words |
| 40746 | KindSigsOnlyAllowedOnGADTs | splices/KindSigsOnlyAllowedOnGADTs | GHC's words |
| 23882 | IllegalDeclaration | splices/IllegalDeclaration, splices/IllegalDeclarationInClass, +1 | GHC's words |
| 24104 | CannotMixGADTConsWith98Cons | splices/CannotMixGADTConsWith98Cons | GHC's words |
| 34949 | EmptyStmtListInDoBlock | splices/EmptyStmtListInDoBlock | GHC's words |
| 99831 | NonVarInInfixExpr | splices/NonVarInInfixExpr | GHC's words |
| 63930 | MultiWayIfWithoutAlts | splices/MultiWayIfWithoutAlts | GHC's words |
| 91745 | CasesExprWithoutAlts | splices/CasesExprWithoutAlts | GHC's words |
| 42974 | ImplicitParamsWithOtherBinds | splices/ImplicitParamsWithOtherBinds | GHC's words |
| 60220 | InvalidCCallImpent | splices/InvalidCCallImpent | GHC's words |
| 18816 | RecGadtNoCons | splices/RecGadtNoCons | GHC's words |
| 38140 | GadtNoCons | splices/GadtNoCons | GHC's words |
| 37056 | InvalidTypeInstanceHeader | splices/InvalidTypeInstanceHeader, splices/TypesShown | GHC's words |
| 78486 | InvalidTyFamInstLHS | splices/InvalidTyFamInstLHS, splices/TypesShown | GHC's words |
| 51603 | InvalidImplicitParamBinding | splices/InvalidImplicitParamBinding | GHC's words |
| 39639 | DefaultDataInstDecl | splices/DefaultDataInstDecl | GHC's words |
| 52078 | FunBindLacksEquations | splices/FunBindLacksEquations | GHC's words |
| 94642 | TypedTHWithPolyType | splices/TypedTHWithPolyType | GHC's words |
| 06568 | SplicePolymorphicLocalVar | QuotedPolymorphic | GHC's words |
| 87897 | SpliceThrewException | splices/SpliceThrewException, splices/ErrorWaitsInSplice, +1 | GHC's words |
| 52886 | InvalidTopDecl | splices/InvalidTopDecl, splices/AddTopDeclsWrong | GHC's words |
| 77923 | NonExactName | splices/NonExactName, splices/AddTopDeclsWrong | GHC's words |
| 86463 | AddInvalidCorePlugin | splices/AddInvalidCorePlugin | left to GHC |
| 67760 | AddDocToNonLocalDefn | splices/AddDocToNonLocalDefn, splices/PutDocWrong | GHC's words |
| 49530 | FailedToLookupThInstName | splices/FailedToLookupThInstName, splices/PutDocWrong | GHC's words |
| 30384 | CannotReifyInstance | splices/CannotReifyInstance | GHC's words |
| 24922 | CannotReifyOutOfScopeThing | splices/CannotReifyOutOfScopeThing, splices/PutDocWrong | GHC's words |
| 79890 | CannotReifyThingNotInTypeEnv | everyday/SpliceReify, splices/CannotReifyThingNotInTypeEnv | GHC's words |
| 65923 | NoRolesAssociatedWithThing | splices/NoRolesAssociatedWithThing | GHC's words |
| 75721 | CannotRepresentType |  | – |
| 39584 | ReportCustomQuasiError | splices/ReportCustomQuasiError | GHC's words |
| 45108 | MismatchedSpliceType | splices/MismatchedBrackets, splices/MismatchedSpliceTypeTyped, +1 | GHC's words |
| 62558 | IllegalTHQuotes | ParseCharacter, Splices3 | GHC's words |
| 26759 | IllegalTHSplice | Splices2 | GHC's words |
| 59185 | NestedTHBrackets | splices/NestedTHBrackets | GHC's words |
| 17599 | AddTopDeclsUnexpectedDeclarationSplice |  | – |
| 25277 | BadImplicitSplice | Naked, Naked2, +1 | GHC's words |
| 57695 | QuotedNameWrongStage | splices/QuotedNameWrongStage | GHC's words |
| 12219 | IllegalStaticFormInSplice | splices/IllegalStaticFormInSplice | GHC's words |

### Foreign functions

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 31136 | NotADataType | ForeignTypes | GHC's words |
| 72317 | NewtypeDataConNotInScope | ForeignNewtype | GHC's words |
| 10964 | UnliftedFFITypesNeeded | foreign/UnliftedFFITypesNeeded | GHC's words |
| 89401 | NotABoxedMarshalableTyCon | ForeignNewtype, ForeignTypes | GHC's words |
| 26070 | ForeignLabelNotAPtr | foreign/ForeignLabel, ForeignTypes | GHC's words |
| 43510 | NotSimpleUnliftedType | foreign/NotSimpleUnliftedType | GHC's words |
| 64097 | NotBoxedKindAny | foreign/NotBoxedKindAny | GHC's words |
| 27555 | ForeignDynNotPtr | ForeignTypes | GHC's words |
| 57638 | SafeHaskellMustBeInIO | foreign/SafeHaskellMustBeInIO | GHC's words |
| 41843 | IOResultExpected | foreign/IOResultExpected | GHC's words |
| 92994 | UnexpectedNestedForall | foreign/UnexpectedNestedForall | GHC's words |
| 57396 | LinearTypesNotAllowed | foreign/LinearTypesNotAllowed | GHC's words |
| 91490 | OneArgExpected | foreign/OneArgExpected | GHC's words |
| 07641 | AtLeastOneArgExpected | foreign/AtLeastOneArgExpected | GHC's words |

### Interface files

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 64852 | BadSourceImport | interfaces/BadSourceImport | GHC's words |
| 58427 | HomeModError | builds/BootMissing, commands/BootMissing | GHC's words |
| 54709 | DynamicHashMismatchError | commands/DynamicHashMismatch | other words in one test |
| 94559 | CouldntFindInFiles |  | – |
| 87110 | GenericMissing | ImportMissing3, builds/DependencyRemoved, +20 | other words in one test |
| 22211 | MissingPackageFiles | commands/PackageFilesMissing | left to GHC |
| 88719 | MissingPackageWayFiles | interfaces/MissingPackageWayFiles | left to GHC |
| 61948 | ModuleSuggestion | ImportMissing4, builds/PackageImportUnknown, +5 | GHC's words |
| 45102 | MultiplePackages | interfaces/MultiplePackages | left to GHC |
| 51294 | NoUnitIdMatching | splices/NoUnitIdMatching | left to GHC |
| 35235 | NotAModule | ImportOwnName | GHC's words |
| 83249 | Can'tFindNameInInterface |  | – |
| 75429 | CircularImport |  | – |
| 53693 | HiModuleNameMismatchWarn | interfaces/HiModuleNameMismatchWarn | left to GHC |
| 47808 | ExceptionOccurred | interfaces/ExceptionOccurred, commands/DynamicHashMismatch, +1 | other words in one test |

### Names that are not in scope

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 76037 | NotInScope | ImportNames, ParseSynonym, +29 | other words in one test |
| 22385 | NotARecordField | RecordUpdate, everyday/RecordNames, +1 | GHC's words |
| 97784 | NoExactName | splices/NoExactName | GHC's words |
| 81573 | SameName | splices/SameName | GHC's words |
| 44432 | MissingBinding | everyday/Unbound, Heads2, +4 | GHC's words |
| 10173 | NoTopLevelBinding | boot/IllegalHsBootForeign, names/NoTopLevelBinding | GHC's words |
| 54721 | UnknownSubordinate | AssociatedTypes, families/AssocDefaultUnknown, +7 | GHC's words |
| 76329 | NotInScopeTc | splices/ReifyInstancesWrong | left to GHC |

### Deriving

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 62016 | DerivErrNotWellKinded | DerivingShapes | GHC's words |
| 07214 | DerivErrSafeHaskellGenericInst | deriving/DerivErrSafeHaskellGenericInst | GHC's words |
| 63174 | DerivErrDerivingViaWrongKind | deriving/DerivErrDerivingViaWrongKind | GHC's words |
| 38996 | DerivErrNoEtaReduce | deriving/DerivErrNoEtaReduce | GHC's words |
| 30903 | DerivErrBootFileFound | boot/DerivClause, boot/DerivErrBootFileFound | GHC's words |
| 54540 | DerivErrDataConsNotAllInScope | deriving/DerivErrDataConsNotAllInScope | GHC's words |
| 10333 | DerivErrGNDUsedOnData | DerivingStandalone | GHC's words |
| 04956 | DerivErrNullaryClasses | deriving/DerivErrNullaryClasses | GHC's words |
| 28323 | DerivErrLastArgMustBeApp | deriving/DerivErrLastArgMustBeApp | GHC's words |
| 82614 | DerivErrNoFamilyInstance | deriving/DerivErrNoFamilyInstance | GHC's words |
| 00158 | DerivErrNotStockDeriveable | deriving/DerivErrNotStockDeriveable, deriving/DerivErrNotStockDeriveableDefaults, +5 | GHC's words |
| 34611 | DerivErrHasAssociatedDatatypes | deriving/DerivErrAssociatedNotLast, deriving/DerivErrHasAssociatedDatatypes | GHC's words |
| 82023 | DerivErrNewtypeNonDeriveableClass | DerivingHaskell98 | GHC's words |
| 26557 | DerivErrCannotEtaReduceEnough | deriving/DerivErrCannotEtaReduceEnough | GHC's words |
| 23244 | DerivErrOnlyAnyClassDeriveable | deriving/DerivErrOnlyAnyClassDeriveable | GHC's words |
| 38178 | DerivErrNotDeriveable | deriving/DerivAnyclassNotEnabled, deriving/DerivErrNotDeriveable | GHC's words |
| 63388 | DerivErrNotAClass |  | – |
| 64560 | DerivErrNoConstructors | deriving/DerivErrNoConstructors | GHC's words |
| 86639 | DerivErrLangExtRequired | DerivingHaskell98 | GHC's words |
| 48959 | DerivErrDunnoHowToDeriveForType | DerivingShapes | GHC's words |
| 30750 | DerivErrMustBeEnumType | DerivingStock, everyday/DerivingWrong | GHC's words |
| 37542 | DerivErrMustHaveExactlyOneConstructor |  | – |
| 45539 | DerivErrMustHaveSomeParameters |  | – |
| 16588 | DerivErrMustNotHaveClassContext | deriving/DerivErrMustNotHaveClassContext | GHC's words |
| 16437 | DerivErrBadConstructor | DerivingExistential, deriving/DerivErrBadConConstraint, +8 | GHC's words |
| 30367 | DerivErrGenerics | deriving/DerivErrGenerics, deriving/DerivErrGenerics1, +3 | GHC's words |
| 58291 | DerivErrEnumOrProduct | deriving/DerivErrMustHaveExactlyOneConstructor, DerivingStock, +2 | GHC's words |

### hs-boot files

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 63610 | MissingBootDefinition |  | – |
| 91999 | MissingBootExport | BootMembers, builds/BootDiffers, +2 | GHC's words |
| 79857 | MissingBootInstance | commands/BootLacks, BootValues | GHC's words |
| 12424 | BadReexportedBootThing |  | – |
| 11890 | BootMismatchedIdTypes | commands/BootDiffers, BootMembers, +2 | GHC's words |
| 15843 | BootMismatchedTyCons | BootTypes, commands/BootTypesDiffer, +1 | GHC's words |

### Codes of earlier versions

| Code | GHC's name | Tests | fhc |
|---|---|---|---|
| 12222 | TcRnIllegalInstanceHeadDecl |  | – |
| 56538 | TcRnNoClassInstHead |  | – |
| 40027 | TcRnNameByTemplateHaskellQuote |  | – |
| 69639 | TcRnIllegalBindingOfBuiltIn |  | – |
| 40887 | TcRnMixedSelectors |  | – |
| 06203 | TcRnBadBootFamInstDecl |  | – |
| 11247 | TcRnBindInBootFile |  | – |
| 39180 | TcRnUnexpectedTypeSplice |  | – |
| 45054 | PsErrUnexpectedTypeAppInDecl |  | – |
| 88634 | TcRnUnpromotableThing |  | – |
| 34699 | UntouchableVariable |  | – |
<!-- end -->
