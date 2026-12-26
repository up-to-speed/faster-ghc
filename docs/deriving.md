# Deriving

`tc.tc_deriving(infos, decls)?` (`src/exact/tc/deriv.blood`) is GHC's `tcDeriving`: it turns the deriving clauses and `deriving` declarations of a group into instances
with renamed code. The instances, and those of their associated types, are in the type checker's environment afterwards; the caller checks the methods.

| File in `src/exact/tc` | From `compiler/GHC/Tc` | What it does |
|---|---|---|
| `deriv` | `Deriv` | which instances the source asks for, and how each comes about: `stock`, `newtype`, `anyclass` or `via` |
| `deriv_infer` | `Deriv/Infer` | the contexts that the source leaves out: a round of solving for each instance until none changes |
| `deriv_utils` | `Deriv/Utils` | what one instance needs (`DerivSpec`), and which classes a type fits |
| `deriv_generate`, `deriv_text`, `deriv_data` | `Deriv/Generate` | the code of `Eq`, `Ord`, `Enum`, `Bounded`, `Ix`; of `Show`, `Read`; of `Data`, `Lift` |
| `deriv_functor`, `deriv_generics`, `deriv_newtype`, `deriv_aux` | `Deriv/{Functor,Generics,Generate}` | the code of `Functor`, `Foldable`, `Traversable`; of `Generic`, `Generic1`; of newtypes and `via`; bindings that instances share |

The code is parsed syntax (`GhcPs`), as in GHC. `src/exact/hs/build.blood` has the functions that build it, `src/exact/core/rdr_names.blood` the names that it mentions.

## Good to know

- **Contexts that the source gives come first.** Those instances are in the environment while the other contexts are inferred, and go out again
  (`s.take_out_insts`) before all are added for good.
- **Code is written after all instances are made,** because GHC writes it only when something looks at it: stock classes when the shared bindings are collected, `newtype` and `via`
  just before the renamer gets to the instance (`rename_deriv`).
- **A substitution shortens kinds.** `substTy` makes `Type` out of `TYPE LiftedRep` even where it replaces nothing, so it may not be skipped: `Rep1` instances have both forms.
- **The checks of `deriving` declarations take unique numbers** with `UndecidableInstances`, because `checkValidInstance` then solves the type's own context.
- **`Generic` with `-O` has `INLINE` pragmas:** `tc.gbl.inline_generics` stands for `-finline-generics` and `-finline-generics-aggressively`.

## Tests

    tests/deriv/run.sh                         # stored programs, 1 second after the tools are built
    tests/deriv/run.sh --programs FILE.hs..    # single programs, compiled with GHC
    tests/deriv/run.sh --ghc async-2.2.6 ..    # packages of the corpus

The exporter's stage `deriving` type checks a group of declarations in advance and writes what `tcDeriving` got and what it gave. Compared are the instances, their code after
renaming, the instances of type families, the names used, and how many unique numbers it all takes, in which order. The stage `generated` has the code of every class for every
data type of a module.

| Programs | Groups that derive something | The same, numbers included |
|---|---|---|
| Hackage corpus | 304 | 304 |
| GHC's own packages, `ghc` too | 323 | 323 |
| GHC's tests of deriving (270 programs) | 252 | 244 |

Of the other eight, one is compiled with `-fdefer-type-errors`. GHC refuses the other seven, and we leave them to GHC without calling them wrong.
