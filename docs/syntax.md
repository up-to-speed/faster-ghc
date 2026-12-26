# The syntax tree

`src/exact/hs` holds GHC's syntax tree. The parser makes it, the renamer and the type checker each make a new one from it, and the
desugarer turns the last one into Core. The tree is a part of the `Store` (`s.hs`), so it shares names, types and variables with `docs/core.md`.

## One set of types for three passes

GHC has the types `HsExpr GhcPs`, `HsExpr GhcRn` and `HsExpr GhcTc`. Here one type serves all three:

- A field that only some passes fill is empty (0) in the others.
- What stands for a name (`IdP`) says itself what it is: `Rdr` after parsing, `NameId` after renaming, `Var`, `DataCon` or `PatSyn` after type
  checking.
- Commands of arrow notation are expressions too (`HsExprNode.Cmd...`), because matches and statements hold either.
- Annotations, tokens and docs aren't kept.

`HsWrapper`, `TcEvBinds` and `EvTerm` are here as well (`Wrapper`, `EvBinds`, `EvTerm`), since the checked tree is full of them.

## `tree.blood` is the source of the other files

Above each variant stands its form: GHC's constructor with its fields in GHC's order.

    /// `HsIf _ cond then_ else_`
    If { cond: HsExpr, then_: HsExpr, else_: HsExpr }

`tools/gen_tree.py` reads the forms and writes `ids.blood` (id types and arrays), `read.blood` (reads GHC's dumps) and `show.blood` (prints).
After a change:

    python3 -I tools/gen_tree.py src/exact/hs/tree.blood src/exact/hs

| Want | Write |
|---|---|
| look at a node | `match t.expr(e) { .If { cond, then_, else_ } => .. }` |
| its place in the source | `t.expr_span(e)` |
| make a node | `t.add_expr(span, .Par { e: inner })` |
| go through a list | `for i in 0..l.len { let x = t.at(l, i) }` |
| make a list | `let b = t.base()`, then `t.push(x)` for each, then `t.list<HsExpr>(b)` |
| a part of a list | `l.take(n)`, `l.drop(n)` |

A field of type `Span` that the form doesn't name is a second place of the node. GHC's dumps don't have it, so the reader takes the node's own place and the printer leaves it out.

The accessor of `HsLocalBinds` is `t.local_binds(..)`: GHC's name in snake case without `Hs`. A renamed module is an `RnModule`, a checked one a
`TcModule` (`module.blood`).

## Test a pass against GHC

GHC writes the tree at each boundary, and the port's result is compared as text:

    bash tools/oracle/stages/build.sh && blood build fhc.exact.core.tool.main -o out/core
    out/stages --stage ps,rn,tc,ds --dump DIR -O0 -c M.hs     # DIR/M.ps, DIR/M.rn, DIR/M.tc, DIR/M.ds
    out/core --print DIR/M.rn                                 # GHC's renamed module, in canonical form

| Stage | What it is | Read with |
|---|---|---|
| `ps` | the parsed module (`HsModule GhcPs`) | `SyntaxDump.read(text, "ps")` |
| `rn` | groups, imports and fixities after renaming | `SyntaxDump.read(text, "rn")` |
| `tc` | what the desugarer gets: `TcGblEnv`'s binds, rules, foreign declarations, instances, ... | `SyntaxDump.read(text, "tc")` |

**In canonical form, two programs that differ only in unique numbers print the same**: `Printer` numbers local names by their text (`x_1`,
`x_2`) and starts again at each top-level binding. A port therefore reads GHC's dump of one stage, runs, prints its result with the same `Printer`,
and `diff`s it with GHC's dump of the next stage. `Printer.places`, `infos` and `uniques` turn on source places, all of a variable's info, and the real unique
numbers. Types with over 100 characters stand as `#hash`; the texts follow at the end.

`tools/oracle/stages/export.py --stage rn PACKAGE.. -- CMD` runs `CMD` on each dump of whole packages.

At the end of a `tc` dump, `things` lists the wired-in and known-key entities that GHC had loaded; `s.known_id(key)`, `known_tycon` and `known_datacon`
find them by the keys of `fhc.exact.builtin`.

## State

Every tree of the corpus is read without a mismatch: the three stages of about 1,090 modules in 157 Hackage packages (3,273 trees), and of
GHC's own 35 packages (5,652 trees of 1,884 modules). The printed form of a module full of extensions doesn't depend on the unique numbers GHC starts with, at any stage.
