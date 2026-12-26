# Core and types

`src/exact/core` holds GHC's types, coercions, variables, declarations and Core expressions, and the functions on them. The renamer,
the type checker, the desugarer and the Core passes of the exact compiler all work on this data.

## The store

One `Store` holds everything of one compiled module. Each kind of thing has an id type (`Ty`, `Co`, `Var`, `TyCon`, `Expr`, ...) that
indexes an array of the store; id 0 means "none". Nodes never change. A "changed" variable is a new entry with the same unique, as in
GHC, so compare variables with `s.same_var(a, b)`, never with `==`. Lists are ranges of shared arrays (`Tys`, `Cos`, `Vars`, `Binders`).

## Conventions of the port

- A GHC function `mkTyConApp` is the method `s.mk_ty_con_app(..)`. Its doc comment starts with GHC's name when the two differ in more than case.
- `mut s: Store` marks functions that may make nodes or load a declaration.
- `Maybe Type`, `Maybe Coercion`, `Maybe Var`, `Maybe TyCon` are ids that may be 0. `MCoercion` is a `Co` that may be 0. Other `Maybe`s are `Option`.
- Make nodes with GHC's functions (`mk_app_ty`, `mk_ty_con_app`, `mk_cast_ty`, `mk_trans_co`, ...) where GHC does, and with `add_ty`, `add_co` where GHC uses
  the bare constructor. The difference reaches interface files.
- Build a list by pushing ids on `s.stack` and taking them off with `s.pop_tys(base)`, `pop_cos`, `pop_vars`. `l.take(n)` and `l.drop(n)` cost nothing.
- Loop over lists by index (`s.ty_at(l, i)`). Never hold a view of the store across a call that takes it `mut`.
- `pprPanic "f"` is `s.panic("f")`: it notes the first reason in `s.refused` and goes on with a dummy. Whoever runs a pass looks there at its
  end and hands the module to GHC.
- Every type and coercion has flags that let functions skip what can't change. `CLOSED`: no free variables. `STABLE`: substitution returns the node itself unless
  it changes a variable in it (GHC's rebuilds what it goes through, which drops reflexive casts, for instance). `NO_CO_VARS`: no coercion variables.
  `SETTLED`: nothing in it can still be filled in, so zonking returns it. `PLAIN`: that, and nothing in it that only the type checker knows. `READ`: comparing the type
  with itself reads no declaration.
- In-scope sets are lazy: `Scope` holds the types whose variables are in scope, and `s.force(scope)` makes the set.
- Declarations load on first use: read them with `s.tycon(tc)`, not from `s.tycons`.
- **Types from interface files load on first use too.** An unread one is the node `Later`, and `s.ty(t)` reads it, so it takes `mut s`. Look where GHC looks and
  not before: the order in which files are read shows in object files ([hi.md](hi.md)). Code that makes a node must not look into its parts; `add_ty` counts
  an unread part as having free variables. Printing doesn't read (`s.seen_ty`), so a test calls `s.look_at_all()` before it prints.
- Sets and maps keyed by uniques are `fhc.exact.Map64` (order of the numbers, like `UniqFM`) and `DMap` (insertion order, like `UniqDFM`) in `s.maps`. A pass over a whole
  program keeps the variables of the outermost level in a table that changes in place (`s.maps.begin_base`, `sink`); a map over it holds only what is its own.
- GHC's free-variable walks go from right to left (`tyCoFVsOfTypes`), but `mapUnionFV` goes from left to right. The order of lists depends on it.

## What is where

| File | From `compiler/GHC/` |
|---|---|
| `types`, `core` | the data types of `Core/TyCo/Rep`, `Core/{TyCon,DataCon,Class,PatSyn,InstEnv,FamInstEnv}`, `Core`, `Types/{Var,Id/Info,Literal}` |
| `wired`, `../builtin/keys` | constants of `Builtin/Types`, `Builtin/Types/Prim`; all keys of `Builtin/Names` (made by `tools/gen_keys.py`) |
| `vars` | `Types/Var`, `Types/Var/Env` |
| `rep`, `fvs`, `subst`, `compare`, `tidy` | `Core/TyCo/{Rep,FVs,Subst,Compare,Tidy}` |
| `type`, `tycon`, `coercion`, `coercion_opt` | `Core/{Type,TyCon,Coercion,Coercion/Opt}` |
| `unify` | `Core/Unify`: matching and unifying types |
| `reduction`, `fam_inst_env`, `inst_env`, `rough`, `flatten` | `Core/{Reduction,FamInstEnv,InstEnv,RoughMap}`; `flatten` is the end of `Core/Unify` |
| `literals` | `Builtin/Types/Literals`: arithmetic and comparisons in types |
| `utils`, `expr_utils`, `tickish` | `Core/Utils`: types of expressions; what expressions are like, and lists of alternatives; ticks, with `Types/Tickish` |
| `expr_fvs`, `expr_subst` | `Core/{FVs,Subst}`: the same as `fvs` and `subst` for expressions, rules and unfoldings |
| `make`, `make_id` | `Core/Make`, `Types/Id/Make`: making expressions, and the functions that come with declarations |
| `unfold`, `arity` | `Core/{Unfold,Unfold/Make}`, `Core/Opt/Arity`: how big expressions are, eta-expansion and eta-reduction |
| `id`, `demand` | `Types/{Id,Id/Info,Demand,Cpr}`: what is known about an Id |
| `literal`, `bignum` | `Types/Literal`, and arithmetic on numbers of any size |
| `build`, `axiom`, `tuples` | `Core/{TyCon,DataCon}`, `Iface/Syntax`, `Builtin/Types`: building declarations |
| `rep_type` | `Types/RepType`: in which registers the values of a type are held, `unwrapType`, how unboxed sums are laid out |
| `datacon`, `con_like`, `multiplicity` | `Core/{DataCon,ConLike,Multiplicity}`: the types and strictness of a worker's fields; constructors and pattern synonyms alike |
| `make_exprs`, `rdr_names`, `type_map` | `Core/Make`, names that generated code uses (`Builtin/Names`), `Core/Map/Type`: maps whose keys are types |
| `predicate` | `Core/Predicate`: classes, equalities and other constraints as types |
| `things` | ours: `s.thing(unique)`, `s.known_id(key)`: what a name stands for (`TyThing`) |
| `print`, `trees` | ours: printing in canonical form ([syntax.md](syntax.md)), and comparing node for node |
| `read`, `join` | ours: reading dumps, into an empty store or one that has interface files |

The passes over whole programs are in `src/exact/simpl` ([simpl.md](simpl.md)), reading and writing interfaces in `src/exact/hi` ([hi.md](hi.md)).

## Tests

    tools/oracle/stages/build.sh && blood build fhc.exact.core.tool.main -o out/core
    tools/oracle/stages/export.py --stage checks,ds,simpl,tidy,prep free-5.2 -- $PWD/out/core

- `checks`: `tools/oracle/stages/Checks.hs` calls GHC's functions on the types and coercions of a program and writes the answers; `tool/checks.blood` calls
  the ported ones and compares node for node. When you port a function of this kind, add it to both files.
- `ds`, `simpl`, `tidy`, `prep`: programs. `tool/lint.blood` checks that every expression has the type its place asks for.

**State.** On 157 Hackage packages, 19,966,228 answers of 45 functions are GHC's, and 7,009,778 expressions have the type their place asks for. The only
differences come from axioms about type-level numbers and symbols: 42 of 201,036 coercions and 1 of 31,799 types.
