# GHC's interface files

`src/exact/hi` reads and writes GHC's `.hi` files.

- **Reading:** what it loads from the 1,801 files of GHC 9.8.4 and the 6,042 of a cabal store is what GHC loads from them at `-O0`: every type,
  constructor, class, function, instance, export and fixity (`tests/hi/run.sh`).
- **Writing:** with all fingerprints computed anew, each of these 7,843 files comes out byte for byte (`tests/hi/write.sh`). Only the fingerprints
  that depend on `hs-boot` files can't be checked, in 143 of them, because nobody installs the interfaces of those.

**Nothing is read before something asks for it.** All files' bytes lie one after another in `Hi.bytes`. Opening a file reads its strings and names
and notes where each declaration starts; a declaration becomes Core data when the type checker first looks at it. There is no tree in between:
`decl.blood` goes straight from the bytes to the `Store`.

**What is read, and when, is GHC's order**, because it shows in object files: names get their unique numbers when a file is opened, and these numbers
decide the order of reference tables. See "The order of reading".

## Asking for things

| What | How |
|---|---|
| Making a file known | `s.add_iface_file(module, bytes)`; the bytes of all files that may be needed come before the compilation, which does no input itself |
| What a name stands for (`tcLookupGlobal` for imported names) | `s.thing_of(name)`, `s.global_id(name)` |
| Something that GHC knows by its key | `s.known_id(key)`, `s.known_tycon(key)`, `s.known_datacon(key)` |
| The data of a type constructor or axiom | `s.tycon(tc)`, `s.axiom(ax)`: load what isn't loaded. More on demand: `s.syn_facts(tc)`, `s.new_rhs(tc)`, `s.fam_flavour(tc)`, `s.axiom_branches(ax)` |
| The data of a constructor | the smallest part that has it: `s.datacon_header(con)`, `s.datacon_context(con)`, `s.datacon_args(con)`, `s.datacon_rep(con)`; `s.datacon(con)` is all of them |
| A type | `s.ty(t)`: reads it if nobody did yet |
| The unfolding of an Id | `s.unfolding(i)`, never `s.unfoldings[i]` |
| Instances of a module | `s.iface_insts(m)`, then `s.inst(i)` for the dictionary function and the types; `s.iface_fam_insts(m)`, `s.fam_inst(i)` |
| Exports, fixities, dependencies, warnings, `COMPLETE` sets | `s.iface_exports(m)`, `s.iface_fixity(name)`, `s.iface_deps(m)`, `s.iface_warns(m)`, `s.iface_complete(m)` |
| Hashes and flags | `s.iface(m)`: a `HiFile` |

Of type constructors, constructors and axioms only the name is known at first, so types can mention them without loading them. A name is enough for
equality, for printing and for `mk_ty_con_app` of anything but synonyms; whoever needs more goes through the functions above, which take `mut s`.

**What GHC knows without a file** comes from an image that `out/stages --builtin FILE` writes with the GHC in use: the names with fixed unique numbers,
the wired-in types, functions and primitive operations, and GHC.Prim's exports. `Store.initial(image)` reads it in 5 ms. Tuples and sums with more
than two parts are made by formula (`core/tuples.blood`).

**At `-O0` GHC ignores most of what a file says about functions** (`-fignore-interface-pragmas`): arities, strictness and unfoldings are skipped, except
compulsory unfoldings. `$dm` methods have those.

## The order of reading

GHC wraps parts of a declaration in `forkM`: they are read when something first looks at them. We read the same parts at the same moments.

**Opening a file** gives every new name in its symbol table a number, then the names that its declarations bring without mentioning them (`$WJust`, `N:Sum`,
`$p1Ord`), in the order of the declarations, then the names of annotated things that the file doesn't export.

**A type is read in one go**, and with it the declarations of all type constructors in it. But these are read later:

| Part | Read when something looks at |
|---|---|
| a declaration | the name, or a type that mentions it |
| the context of a constructor (`CON_CONTEXT`); its arguments (`CON_ARGS`) | any of its equalities or constraints; any argument |
| how a constructor stores its arguments (`dcRep`, `CON_REP`) | its worker or wrapper. If it has a wrapper, the wrapper's variables take their numbers now: those for the context before the arguments are read, the others after. A field that is unpacked through a newtype has the synonym in its type read before its variable takes a number |
| the kind of a promoted constructor after its `forall`s | that part: it needs the constructor's arguments (`s.promoted_kind`) |
| the right side of a synonym or of a newtype; the flavour and the equations of a family | the same |
| what is known about a synonym (`isTauTyCon`, `isFamFreeTyCon` ..), each fact by itself | the same question (`s.syn_fact`) |
| whether values of a type always have one representation | `tcHasFixedRuntimeRep`: `fixed_lev`, `fixed_rep` are `.None` until then |
| the type of each method, defaults of associated types | the same |
| each superclass | that superclass: `s.imm_super_class(c, tys, i)`, `s.next_super_class` |
| the type of an instance's dictionary function | the instance, when a lookup considers it |
| the operations of a dictionary function's unfolding, all in one go | one of them (`s.dfun_ops`). Each goes through the occurrence analyser by itself (`s.dfun_op`). The rule of a class's method only asks whether the argument is an instance, so nothing is read if a program's rule for the method wins (`s.con_arg`) |
| a whole pattern synonym | anything about it, even its name |
| the variables of a pattern in an unfolding, and with them the arguments of its constructor (`HiPattern`) | the pattern, or any local variable in its arm: then those of the patterns around it come first. Existential ones come as soon as something in the arm looks up a type variable |
| the type of the variable of a `case` or a lambda in an unfolding, and what a synonym at its head means | the same: GHC asks whether the variable is a coercion (`s.look_at_local`). For a `case` an alternative with a constructor asks, too, before the constructor is read (`tcIfaceAlt`) |
| the types of a tuple's parts in an unfolding | each by itself, usually the occurrence analyser (`s.expr_type_later`) |
| the type of a `case` in an unfolding | that type. The simple optimiser and substitutions don't: they keep the substitution with it (`s.subst_ty_later`) |
| whether `C a => t` is a type or a constraint, in the type of a class's selector (`s.open_arrows`) | the arrow of that type or its kind. That reads as much of `t` as its own kind needs (`s.arrow_sort`). Types from interface files say it themselves |
| the right side of a newtype's axiom | that side. For a newtype without parameters a look at the left side reads nothing (`s.branch_left`) |
| the file that an axiom in a coercion comes from | the axiom, before its arguments are read |
| a type under a substitution | the same type, and that looks at all its parts: of an application at the argument before the function, of a cast at the coercion before the type. So a type waits, too, if only a part of it does (`s.subst_looks`) |
| the coercion between the kinds of an argument that nothing depends on | nobody, if both types are the same (`s.opt_phantom_univ`) |
| whether the arrow in a coercion between functions is `->` or `=>` (`FunFlag.Later`) | the finished coercion, in the simplifier: `s.look_at_co` (`seqCo`) |
| the type on one side of a coercion's part, if the equation of an axiom gives it | that type (`s.part_kind`). To see that a cast does something (`isReflexiveCo`), GHC compares both sides from the outside in, and mostly needs no part |

**The first look at any name that comes with a declaration** (a constructor, a method, a selector) makes `dcRep` for all constructors of the type.

**Passes stop looking where GHC's do,** and look where GHC's look. Thirteen places where that matters:

- `lookupId` opens a function's file at once, but reads its declaration only when something uses it: `tc.lookup_id_later(name)` gives the name back, and
  `s.looked_up_id(x)` the variable.
- A lookup among instances reads them one after another, the module's own first, and stops when the answer is known. `s.lookup_inst_env` gives those that
  match; `s.inst_unifiers`, for callers that need to know, whether others may match later.
- The front end takes the instances of type families that are in sight, and then reduces a type with them. If a synonym in the type opens a file with more instances, they count only for
  the next type (`s.fix_instances_for_type`).
- `s.can_unfold_id(v)`, `s.id_discounts(v)` and `s.is_compulsory_at(i)` answer questions about an unfolding without working it out.
- With `-O`, the passes work out much of what they know about a function only if they need it: the simplifier its rules and unfolding (`ArgInfo.is_full`), the demand analyser the types
  of the parts of a dictionary (`s.field_tys(con, args)`), the CPR analyser the results of arguments (`CprScope`), FloatOut whether an expression surely fails (`BotStr`), and all of them
  whether a lambda is called only once (`ShotAsk`).
- The specialiser looks for a call's last dictionary that is worth a copy, and leaves the dictionaries before it until something asks what is free in that call: the next `let`, or
  the binding of the function (`Specialise.settle`).
- `s.occur_analyse_template(e)` goes through an unfolding as it was read, and looks at each variable that it comes to. Right sides of dead bindings aren't analysed: patterns in them
  never get their numbers.
- A new instance of a type family opens all interfaces with family instances that the imports reach (`tc.load_dependent_fam_inst_modules`). Each `deriving Generic`
  is one.
- The check that imported equations of type families don't contradict each other asks for each argument of an equation whether its type constructor is a data family, as long as
  equations are left that could match. That reads the family's flavour.
- The search for cycles among type synonyms (`checkSynCycles`) visits the synonyms that a right side mentions in the order of their uniques.
- `mkTyConAppCo` looks at a type constructor's details only: of a promoted constructor that doesn't read the argument types (`s.tycon_details`, not `s.tycon`).
- A scope is lazy: `instantiateSigma`, `tcInstType` and `tcInstTypeBndrs` look at a body's free variables only when a substitution meets a binder, and then the new variables have
  their numbers already.
- `tcEqType` and Core's `eqType` go through both types even if they are one node, and expand the synonyms in them. So `s.tc_eq_type` and `s.eq_type` do that once per node,
  and then set the flag `READ`.
- The arity analysis asks for the arity of a variable from a recursive `let` only where that variable is used (`AritySig.OfId`). The answer needs to know whether the variable's type is
  empty, and for a dictionary that reads all superclasses of its class.
- The pattern checker compares expressions (`pmc/core_map.blood`), and all dictionaries of one type count as the same there. To see that a variable is one, GHC looks at all superclasses
  of its class. It asks only for variables that the comparison comes to, and never for those in what a `case` looks at.

In the code, an unread type is the node `Later`, and `hi/later.blood` reads it. GHC's `Starting fork { .. }` in `-ddump-if-trace` corresponds to `begin_fork`.
To compare the order with GHC's:

- `tools/oracle/timeline` is GHC with its counter in front of each line that it traces. With `STACK=TEXT` it also notes what GHC is evaluating when it traces TEXT, and
  `stack.py` prints that with the names of GHC's functions: they tell who looks at a declaration that we don't read there.
- Only `-ddump-if-trace` leaves GHC as it is. With `-ddump-tc-trace` it evaluates more, and takes other numbers. If the object file of the run with the trace isn't the one from plain `ghc -c`,
  the trace shows another compilation. Delete the old object file first: GHC doesn't compile a module whose files are up to date.
- `compile-tool --events` prints what we read, with our counter. `--stop N` crashes at the N-th of these events: a development build then shows what asked for it.
- Our `ghc` writes the same events into the file that `FHC_EVENTS` names, also for modules with splices. With `FHC_EVENTS_PASS=N` the program after the Core pass N stands
  among them; 0 is the desugared one. With `FHC_EVENTS_STOP=N` it crashes at the N-th event, as `--stop` does, and with `FHC_EVENTS_NUMBER=N` where it takes the unique number N. `fhc build` does all
  this for the module that `FHC_EVENTS_MODULE=UNIT:MODULE` names. GHC's `-ddump-ds` and `-ddump-prep` show the numbers of its names in the same way.
- Where a splice asks something, GHC's `-ddump-if-trace` has `reify NAME`, and our events have `the splice asks question N`, with the number from `helper/Splice.hs`. The helper gives some answers
  itself, because splices ask the same over and over: `asking` in there says when.
- `tc.s.trace_tc("newTcEvBinds")` in our type checker stands where GHC has `traceTc "newTcEvBinds"`, and adds a line to the events. The first of these at which
  the counters differ is close to the place where one side takes a number too many.

## Modules with an `hs-boot` file

**Of a module with two interface files GHC opens one, and stays with it.** An import takes the file that it names. For all other modules the imports decide together
(`eps_is_boot`): the `hs-boot` file counts if the interface of an import says so in its dependencies and no other import says the opposite, even where the real file is
within reach. The driver offers both files (`SessionModule.boots`, `s.offer_boot_file`), and `s.choose_iface_file` picks one when the renamer has read the imports.

**The module's own `hs-boot` file is read twice** (`hi/own_boot.blood`). `s.add_self_boot` adds the copy that the module is compared with. The other copy is read when
an interface mentions a type of the module that isn't checked yet: GHC takes the declaration from there. Our types mean the module's own type from the start, so
that copy takes the numbers that GHC takes, and tells what the type is as long as the module's own isn't checked (`s.stand_in`): the check of another type or a splice
may ask for that. The names in both copies have names of their own in the store, without numbers of their own.

Some of what GHC took from the second copy stays as it was when the module's own type is there. A type that an interface file named then has no constructors for whoever asks later what it is
made of (`s.hides_constructors`). An instance of the module's own class and a pattern with one of its own constructors, both in an unfolding, read the declaration in the second copy, too
(`s.meet_own`).

**The comparison reads the first copy.** Before it compares anything, GHC reads everything that the file declares, in the order of the unique numbers
(`Tc.boot_dfuns`). It compares a class from its last part to its first: associated types, methods, superclasses. A closed family's axiom isn't in the
environment by then, so it comes from the second copy (`Store.own_axiom`).

**A function from an `hs-boot` file** has the unfolding `BootUnfolding`. Whoever writes a call of it into an interface forbids inlining (`noinline f`).

## Writing

`s.make_iface(new)` gives the bytes of a new module's interface file (`new.blood`). `NewIface` is what a compilation must hand over: declarations, instances,
exports, fixities, pragmas, and four things that are computed from what the renamer and the flags say:

- `s.check_safe_imports` (Safe Haskell): `mi_trust`, and the packages that must be trusted,
- `s.mk_dependencies` (`mkDependencies`): `mi_deps`,
- `s.mk_module_usages` (`mkUsageInfo`): the fingerprints of all that was used of other modules,
- `IfaceFlags.flag_hash`, `opt_hash`, `hpc_hash` (`flags.blood`).

`tests/hi/new.sh PACKAGE..` compiles packages with GHC, takes these inputs from it, and compares the whole files.

**A new interface is first put together as a draft**: a `HiFile` like any other, with bytes and tables of its own but without fingerprints. Then

- `s.add_fingerprints(file)` computes them (`addFingerprints`) and finds the order of the declarations,
- `s.write_iface(file)` gives the bytes of the file.

Both copy values from one place to another with the functions that `tools/gen_hi.py` makes (`copy.blood`). `HiOut.names_as` says how strings and
names are written there: `Numbered` with the tables of the file, `Literal` in full, `Hashed` by the fingerprints of what they stand for, and `Free`
only notes the names.

**Declarations are written straight from Core data into the format** (`put_type.blood`, `put_expr.blood`, `put_decl.blood`; GHC goes through its `Iface`
types). `s.put_decl(thing, mut o)`, `s.put_inst` and `s.put_fam_inst` are what `tyThingToIfaceDecl`, `instanceToIfaceInst` and `famInstToIfaceFamInst`
followed by `put_` are in GHC. `s.put_rules` writes rules, which only `-O` puts into a file.

**With `-O` the code generator has the last word about functions.** The interface is made before the code; then `s.add_code_facts(mut x)` (`code_facts.blood`, GHC's `updateDecl`) adds
to each function whether it refers to anything that is evaluated at most once (`HsNoCafRefs`), what callers may know about its closure (`HsLFInfo`), and which of its results are
evaluated already (`HsTagSig`).

- `tests/hi/write.sh` loads all declarations of existing files and writes them again. The few that differ do so because reading simplifies types, as
  GHC's reading does (`TYPE LiftedRep` becomes `Type`).
- Files hold tidied names, so this test says nothing about the names of type variables that `put_ty_con_decl` tidies itself.

**What a fingerprint is made of:** the MD5 sum of what GHC would write to an empty buffer, where pointers count from the start.

- Of a declaration: the module, the declaration, and what else belongs to its name: fixity, instances, rules, annotations (`put_abi`). Names appear as
  fingerprints, so declarations are done in the order of their dependencies. Those that need each other are done together, first with the numbers 0, 1,
  2, .. as their fingerprints.
- Of other names that a declaration brings, such as constructors: that of the declaration and the name (`Store.name_hash`).
- Of the module: see the end of `add_fingerprints`.

## The format

`format.txt` describes it after GHC's `Binary` instances, and `tools/gen_hi.py` makes `skip.blood` (goes over a value) and `show.blood` (prints one) from it.

- Start: magic `0x1face64`, version `9084`, way, hash of the source, then pointers to the extension fields, the strings and the symbol table, 4 bytes each,
  counted from the start of the file, big-endian.
- Numbers are LEB128, signed for `Int` types and unsigned for `Word` types and characters; tags, `Bool`, `Word8` and `Int8` are a byte.
- `lazyPut` puts a pointer to the end of a value before it, so that it can be skipped.
- A name is an index into the symbol table, or `0x80000000 | tag << 22 | number` if GHC knows it by its unique number.

`out/hi-tool IMAGE show FILE` prints a file with every field, which `ghc --show-iface` doesn't.

**In Blood `r.at += h.count(mut r)` reads `r.at` before the call** and loses how far the call moved it. Bind the count first.
