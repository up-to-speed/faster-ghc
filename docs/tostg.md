# Core to STG

`src/exact/tostg` turns the Core program of a tidied module into the final STG program, from which `src/exact/stgcmm` makes Cmm.

| File | From `compiler/GHC/` | What it does |
|---|---|---|
| `prep` | `CoreToStg.Prep` | brings Core into the shape of STG: arguments become variables or literals, constructors and primitive operations get all their arguments, every local variable gets a number of its own |
| `core_to_stg` | `CoreToStg` | translates expressions; types, casts and type arguments go away |
| `unarise` | `Stg.Unarise` | takes unboxed tuples and sums apart, so that every variable is one value |
| `cse` | `Stg.CSE` | with `-O`: a constructor application that is there already isn't made again |
| `lift` | `Stg.Lift` and below | with `-O2`: a local function becomes one of the top level, with its free variables as more parameters, if the program then allocates less |
| `fvs` | `Stg.FVs` | sorts the top-level bindings by dependency; lists each closure's free variables |
| `infer_tags`, `rewrite_tags` | `Stg.InferTags` | finds out which pointers are known to be tagged, and evaluates what strict fields want tagged |
| `rows` | ours | the tables of `fhc.exact.stg.Module`: what later stages ask about a variable, a constructor or a type, worked out once |
| `rational` | `fromRational` | fractions to the bits of the nearest `float` or `double` |

`fhc.exact.backend.compile` runs these and all that follows, from the tidied program to the object file. By hand:

    let prepared = fhc.exact.tostg.core_prep(mut store, binds, tycons)   // `store` is a `fhc.exact.core.Store`
    let t = fhc.exact.tostg.ToStg.new(move store)
    t.program(prepared, tycons)                     // now `t.m` is a `fhc.exact.stg.Module`, `t.s` the store
    t.stg_to_stg(options)                           // `options`, a `fhc.exact.stg.Options`, says which of the passes of `-O` run
    t.exported_tags()                               // what the interface file says about tags, if it is made with `-O`

`t.of` gives the Core variable behind each row of `t.m.vars`. What GHC would panic on, and what isn't ported, is noted in `t.s.refused`.

Programs have long chains of `let`s, in bodies and in right-hand sides, so every pass keeps a stack of steps and never recurses.

## What GHC does in an unexpected way

- **At `-O0` the interface file takes nothing from the back end** (`mkFullIface` leaves out `updateDecl`), neither tags nor whether something is
  a CAF. So the `.hi` file can be written before the object file.
- **CorePrep, CoreToStg, the unariser, the free variables and the search for tags all run in that order for the whole module**, and only then the
  rewriting with tags. This is the order in which they take unique numbers.
- **CorePrep reads interfaces.** `initCorePrepConfig` looks up `bigNatFromWordList#`, which loads GHC.Num.BigNat (161 numbers) if nothing has yet,
  except in ghc-prim and ghc-bignum; the first big literal of a session loads GHC.Num.WordArray (58 numbers). All stages after it can be the first
  to look at an imported declaration, too: see "Numbers" below.
- **CorePrep adds missing lambdas late:** around an argument when something looks at the bindings that it made, in a `let` nearly at once, in a recursive group when the next pass comes. Then it
  looks at the type of the first new variable only (`s.eta_expand_lazily`).
- **The parameters that CorePrep adds are called `eta_B0`, `eta_B1`, .. with the same unique numbers everywhere**: those of constructors' workers, of
  primitive operations with too few arguments. In a dump they share a name.
- **Variables without a value** (`State# s`, coercions) count as unboxed tuples for the unariser. `(# a #)` counts as unlifted, so a variable of that
  type counts as tagged.
- **A type from an `hs-boot` file is abstract**, so GHC takes it for one that may be a function. Whether it has that version of a type or the
  real one is a matter of the module's imports ([hi.md](hi.md)). The exporter gives such types rows of their own.
- **Unariser.** Each unboxed tuple or sum that is built takes one unique, which nothing uses. Casts of a sum's fields take theirs only when something looks at them: the free
  variable pass, for all but the outermost ones. `look_at_casts` has the order. The lambda lifter looks before that, if it runs: it goes through each top-level binding from the
  outside in, and at every `let` it looks at the casts in what it asks about (`Lifter.look`). So casts take numbers between those of the functions that it lifts. The right side
  of an alternative is evaluated as soon as it is done, so casts that stand directly there take their numbers at once. That includes what stands inside the casts of the pattern's
  own fields (`put_casts`).
- **Many functions have the same parameter.** A function whose arguments all have no value gets the parameter `void`, always the same one. Inside another such function the two passes
  of `-O` rename it (`enter_params`), each by its own idea of what is in scope.
- **Tags.** The rewriting pass takes two uniques for each variable it makes and uses the second. Of a recursive group, GHC puts only functions
  about which it knows *nothing* into the interface (`collectRec` tests the wrong way round).
- `(# #)` counts as an enumeration type.
- **`{-# SCC f #-}` leaves a tick in the program even without `-prof`,** and STG keeps it (`.Tick`). It has no code of its own, but GHC doesn't look through it when it asks what an
  expression is. A constructor under a tick becomes a thunk, `f = g` isn't a static indirection, and a `case` of an evaluated variable under a tick makes its alternatives check the
  heap themselves.

## Numbers

Every unique number that GHC takes from its counter shifts all later ones, and the later ones are in the names of local labels. The back end also takes
numbers whenever it is the first to look at something in an interface file ([hi.md](hi.md), "The order of reading"):

- CorePrep opens the files of the functions that it calls itself, such as GHC.Num.BigNat for big literals. `compile` does it at the same places.
- The code generator asks of a type only whether its values may be functions (`mightBeFunTy`). For the answer it takes newtypes and classes with one method
  apart, such as `CInt` or `HasResolution E12`, and in one of 60 modules nothing before had to.

Our STG has no types, so `ToStg` answers that question for every variable before the code generator runs. What it has to read for an answer takes numbers from a
counter of its own (`pieces.blood`), and the variable gets a note of it (`Var.ask`). Where GHC's code generator looks at the answer, ours looks at the note, and
only then does the reading take its numbers from the real counter. How many it takes depends on what was read before: a name gets its number with the first file
that has it. So the note says which files and declarations were needed (`hi/ahead.blood`), and they are counted when something looks at it. A file and a
declaration in it are two notes, because another variable may need the file alone. GHC looks at the answer for

- a variable that is called or examined by a `case`. Passing a local variable on doesn't look;
- an imported value or a static closure, however it is used, because the answer decides the tag of the pointer;
- a thunk with free variables, when the code for its `let` is made;
- a thunk without free variables, when something needs its size: the heap check around it, or a `case` that must know whether memory was allocated before it.

The last pass on STG looks as well, before the code generator starts: to find out which values need a tag (`rewrite_tags.blood`), it asks about each imported value that is an
argument of a constructor, or of a function that wants tagged arguments.

`compile-tool --events` prints what is read and in which pass, `ghc -c -O0 -v2 -ddump-if-trace M.hs` says the same of GHC.

## Tests

    tests/tostg/run.sh                      # three stored modules
    tests/tostg/run.sh --ghc async-2.2.6    # packages, compiled with GHC

Both compare each top-level binding with GHC's, with all that is known about its variables, uniques included, after CorePrep and after the last pass on
STG; then the object files. By hand:

    tools/oracle/stages/build.sh && blood build fhc.exact.tostg.tool.main -o out/tostg
    tools/oracle/stages/export.py --stage tidy,prep,stg0,stg async-2.2.6 -- $PWD/out/tostg prep -v

`stg0` instead of `prep` stops after CoreToStg and `stg` after the passes, both from GHC's `prep`, or with `--from-tidy` from ours; `print` writes a dump as text.

From GHC's tidied program on:

| Packages | Bindings after CorePrep | of the final STG | Object files |
|---|---|---|---|
| 34 in GHC's own source | 145,996 of 145,996 | 149,135 of 149,136 | 994 of 1,009 |
| `ghc` | 163,643 of 163,646 | 166,899 of 167,650 | 738 of 744 |
| the 140 of the corpus that compile without a configure step | 116,309 of 116,309 | 117,222 of 117,229 | 1,298 of 1,328 |

- The other 51 objects differ only in numbers of local labels. The shared objects that `-dynamic-too` makes of the corpus are all right.
- Of the bindings, 757 are in 6 modules that switch `-O2` on themselves, and 2 have numbers that a late read shifts.
- Objects with a C part and those of modules with `-O` aren't counted. Whole packages with `-O1` and `-O2` are compared by their finished files ([simpl.md](simpl.md)).

## Missing

- Ticks of `-g`, `-prof` and `-fhpc`.
