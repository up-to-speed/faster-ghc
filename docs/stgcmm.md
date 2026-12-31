# STG to Cmm

`fhc.exact.stgcmm` turns a module's final STG into Cmm, which goes on to [the Cmm passes](cmm.md). It is a port of
`GHC.StgToCmm.*`, `GHC.Cmm.Graph` and `GHC.Cmm.CallConv`. Statements, blocks and declarations come out exactly as GHC's, and it
knows in which order GHC gives the uniques in them their numbers.

## Using it

```blood
let source = fhc.exact.stgcmm.Source.new(move names, module_, options, move program)
let c = fhc.exact.stgcmm.Gen.new(source)
while c.next() {
    // c.g is the next group. If c.refused isn't empty, it says what isn't ported, and the group is wrong.
}
```

`program` is a `fhc.exact.stg.Module`. STG there has no types: whoever makes it answers in advance what StgToCmm asks about them, such as
how a variable is held and whether it might be a function.

`Source` is what all groups share, and nothing changes it. So several `Gen`s can make different groups of it at the same time (`Gen.make`); `src/exact/backend/threads.blood`
does that for big modules. Strings that the code generator makes, such as `(,) $dEq`, belong to the labels of a `Gen` (`Labels.str`), not to `source.names`.

## The files

| File | Does | GHC (`compiler/GHC/StgToCmm/`) |
|---|---|---|
| `module.blood` | the groups of a module: one for each top-level binding, then the tables and constructors of its types | `../StgToCmm.hs` |
| `bind.blood` | closures: static ones, those on the heap, their code | `Bind.hs`, `DataCon.hs` |
| `expr.blood` | expressions, `case`, join points, calls | `Expr.hs`, `Layout.hs` |
| `heap.blood` | allocation, heap and stack checks | `Heap.hs` |
| `prim.blood`, `arrays.blood` | primitive operations | `Prim.hs` |
| `foreign.blood` | calls of C | `Foreign.hs` |
| `closure.blood` | how closures are laid out, called and labelled | `Closure.hs`, `ArgRep.hs`, `Layout.hs` |
| `utils.blood` | literals, parallel assignments, switches, calls of the runtime | `Utils.hs`, `Lit.hs`, `../Cmm/Utils.hs` |
| `graph.blood` | arguments and results in registers, procedures from lists of statements | `../Cmm/Graph.hs`, `../Cmm/CallConv.hs` |
| `monad.blood` | the state, variables, lists of statements and declarations | `Monad.hs`, `Env.hs`, `Sequel.hs` |
| `hand_written.blood` | the group of a `.cmm` file ([cmm.md](cmm.md#hand-written-files)) | `../Cmm/Parser.y` |

`src/exact/builtin/primops.blood` has GHC's table of primitive operations; `tools/gen_primops.py` makes it from GHC's sources.

## What is done differently

- `cgExpr` calls itself for every `let` body and every alternative. Here `Gen.expr` is a loop, and `Gen.frames` says what to do after
  each part, so deep nesting needs no stack.
- GHC makes the code of a closure in the middle of the code that allocates it. Here the closure waits until that code is done.
  Its uniques come from a branch of the supply of its own, and its declarations go where GHC has them.
- A heap check comes before the code whose allocations it adds up. GHC uses the result before it exists; here offsets from `Hp` are made
  with `UNKNOWN_HP` and corrected when the size is known (`Gen.settle_hp`).

## When uniques get their numbers

GHC gives a unique its number when something first looks at it. The code generator only passes uniques on, so they get their numbers
while its result is used: the passes ask for a declaration, build its graph, transform it and ask for the next. The numbers decide
the order of blocks and the names of local labels. `Graph.looks` says which uniques GHC looks at before the passes see a graph, in order:

- The entry block's label comes first, then the statements are gone through. **A block's label is looked at when the block is
  finished**, by its last statement or by the next label.
- The statements are a list that is only evaluated on demand. Items added with `snocOL` (`emitAssign`, `emitStore`, `emitLabel`,
  `emitOutOfLine`) wait. Items added with `appOL` (`emit`, for what `mkAssign`, `mkJump`, `mkCmmIfThenElse` and the like return) are evaluated
  with the list they end, as a run. Going through a list evaluates its runs, last to first, before its first
  item comes. `Code` in `monad.blood` and `Gen.flatten` in `graph.blood` have the details.
- **GHC's optimizer decides whether a new item or the list before it is evaluated first.** It inlines `emit` into some functions of the code generator, and there the new
  item comes first: in calls and evaluations whose result is needed or returned (`emitCallWithExtraStack`, `emitEnter`), in returns to the caller (`emitReturn`), in
  safe foreign calls, and in the code before a recursive group. Everywhere else the list comes first. So of a run GHC evaluates these items first, last to first, and then the
  others, first to last. `Gen.start_ahead` marks the first kind. Only GHC's final STG of its own modules shows which kind an item is.
- Evaluating such an item looks at few uniques:

| Item | GHC looks at |
|---|---|
| `mkAssign l r` | `r`, if it is a register or loads through one; if it is a register, `l` too, because it compares them |
| `copyOutOflow` (calls, jumps, returns) | the label to return to, then the arguments whose types it needs: up to the first that finds no register. The other types come with the first store to the stack, last to first, because each place there is the sum of the sizes after it (`SlotLook`) |
| `copyInOflow` (parameters, results) | the registers, up to the first that finds no register |
| `mkCmmIfThenElse'` with an unlikely condition | the condition |

- The declarations of a group are a list too. The code generator runs for a closure's body or a join point when that part of the list is
  evaluated, and looks at some uniques itself: the label that calls of the function itself jump to, the argument of `assignTemp`, the registers that
  `unscramble` compares, the result of `emitMemcmpCall`. These come before those of the next procedure.
- The code of a `case` with a single alternative that no constructor or literal chooses, such as `(# x, y #) -> ..` or `_ -> ..`, may run after
  the alternatives of an enclosing `case` that come later: GHC runs what a heap check covers (`getHeapUsage`) when something needs its result or
  the state after it, and it needs only the results of alternatives that it has to choose from. `RunWhat` in `monad.blood` has the details.

Two things take numbers in between. The code generator can be the first to look at a type from an interface file ([tostg.md](tostg.md), "Numbers"):
`Graph.looks` then has the note that `Var.ask` brought along. And the string of a closure that only unpacks it (`stg_unpack_cstring`) gets its number in the
native code generator, after that has split its supply for the group's first declaration.

## Checks

`tests/stgcmm/run.sh` compares three stored modules, 1,738 groups: their Cmm, the raw Cmm that [the passes](cmm.md) make of it, and the objects that
[the native code generator](ncg.md) and the assembler write in the end. It takes two seconds. `run.sh --flags` compiles two of them with ten flags
that change the code; `run.sh --ghc PACKAGE..` compares whole packages, for static and for shared libraries. `stgcmm time FILE.stg..` measures the
speed.

From GHC's STG on, with all of GHC's unique numbers:

| Packages | Groups of raw Cmm | Objects |
|---|---|---|
| the 35 in GHC's own source, `ghc` and `base` among them | 655,518 of 655,518 | 3,498 of 3,498 |
| the 140 of the corpus that compile without a configure step | 233,250 of 233,250 | 2,570 of 2,570 |

`Options.loopification` and `Options.fast_pap_calls` are what `-O` changes here. With them, 1,839 of 1,839 groups of Cmm are GHC's in the 14 modules of GHC's own packages that
ask for `-O` or one of its passes themselves.

Not compared are 86 objects into which GHC links a C part (`"wrapper"`, `capi`, `foreign export`).

## What is missing

Modules that need one of these go to GHC (`Gen.refused`):

- vectors: GHC's own code generator can't compile them either
- `-prof`, `-ticky`, `-fhpc`, `-finfo-table-map`, `-g`, `-fcheck-tag-inference`: `-O0` has none of them, and the exporter refuses them
