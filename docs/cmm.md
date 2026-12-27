# The Cmm passes

`fhc.exact.cmm` turns the Cmm that STG becomes into the raw Cmm that [the native code generator](ncg.md) takes: it lays out stack
frames, saves and reloads variables around calls, and makes info tables and SRTs (the static reference tables of the garbage collector).
It is a port of what `GHC.Cmm.Pipeline` and `GHC.Cmm.Info` do on arm64 macOS, with and without `-O`. Blocks, statements and unique numbers
come out exactly as GHC's.

## Using it

```blood
let passes = fhc.exact.cmm.Passes.new(options)
let srts = fhc.exact.cmm.Srts.new(module_, external_dynamic_refs)
let unit = fhc.exact.cmm.Unit.new()
// for each group, in order: put it into `unit.g`, then
passes.run(mut srts, names, mut labels, mut uniques, mut unit)
```

- `options` (`PassOptions`) says which of the passes that `-O` adds are to run. The empty one, `PassOptions {}`, is `-O0`.
- `Srts` holds the state GHC keeps for a whole module: which SRTs and static closures exist already. Nothing else depends on the groups before. So `run` has three
  parts, and only the second needs the groups in their order: `passes.first`, `unit.make_srts`, `passes.last`. A `Unit` keeps what one part leaves for the next.
- GHC runs the passes on one more, empty group after the last one of a module. It costs unique numbers, so do the same.
- A hand-written `.cmm` file is one group; use `run_file` for it. GHC starts its declarations each with no SRTs known.

## The steps

| File | Does | GHC (`compiler/GHC/Cmm/`) |
|---|---|---|
| `pipeline.blood` | runs the steps for each declaration, then those for the group | `Pipeline.hs`, `Info.hs` |
| `flow.blood` | a procedure's graph as arrays, joins blocks, skips empty ones | `ContFlowOpt.hs`, `Dataflow/` |
| `switch.blood` | turns `switch` into comparisons and jump tables | `Switch/Implement.hs`, `Switch.hs` |
| `common_blocks.blood` | with `-O`: keeps one of several blocks that do the same | `CommonBlockElim.hs` |
| `sink.blood` | with `-O`: moves an assignment to the place where its variable is used, and drops it if there is none | `Sink.hs` |
| `layout.blood` | finds proc points and live variables, lays out stack frames | `LayoutStack.hs`, `ProcPoint.hs`, `Liveness.hs` |
| `safe_call.blood` | replaces safe foreign calls by unsafe ones between `suspendThread` and `resumeThread` | `LayoutStack.hs` |
| `srt.blood` | finds what each closure refers to (`CafAnal`, `Refs`), builds SRTs (`Srts`) | `Info/Build.hs` |
| `info.blood` | info tables as data | `Info.hs` |
| `later.blood` | gives numbers to uniques where GHC does | |
| `clabel.blood`, `expr.blood`, `opt.blood` | labels, expressions, constant folding | `CLabel.hs`, `Expr.hs`, `Utils.hs`, `Opt.hs` |
| `read.blood`, `print.blood` | read GHC's data (see [exact.md](exact.md)), print Cmm to compare it | |

With `-O` the blocks are joined and skipped a second time at the end (`cmmCfgOptsProc`). GHC looks for static references before that, in the graph as it was, but takes
the info tables from after it, and `Passes` does the same.

Inside a procedure, a block's number is its place in the ascending order of block labels, because GHC goes through its `LabelMap`s in that
order. `Flow` keeps everything about blocks in arrays indexed by that number.

## Unique numbers

GHC gives a unique its number when something first looks at it. STG to Cmm takes most of its uniques without looking at them, so these
passes decide the numbers, and with them the order of blocks and the names of local labels. The port does the same:

- STG to Cmm takes its uniques with `Uniques.take_later`: they have no numbers yet.
- `Graph.looks` lists those that GHC looks at while it builds a procedure's graph, which it does when the first pass asks for the graph.
  [stgcmm.md](stgcmm.md) says which ones they are.
- The passes call `Uniques.look` where GHC first looks at a unique. In the end `Group.settle` and `Labels.settle` put the numbers in.
- After `Passes.run` one kind of unique may still have no number: that of the string of a static closure that only unpacks it
  (`stg_unpack_cstring`). The native code generator gives it one (`Labels.look_at_decl`), as GHC's does.

## Checks

`tests/cmm/run.sh` compares two stored modules, 509 groups, in under a second. `run.sh --ghc PACKAGE..` compiles packages with GHC and
compares every group of every module, for static and for shared libraries. During development these were GHC's, with all their unique
numbers and with GHC's counter after each group:

- 233,250 of 233,250 groups of the 140 packages from Hackage that compile without a configure step
- 655,518 of 655,518 groups of the 35 packages in GHC's own source, `ghc` and `base` among them (`tools/oracle/stages/ghc_source.py`
  prepares them)
- 1,853 of 1,853 groups of the 14 modules in GHC's own packages that ask for `-O` or one of its passes themselves
- all 13 `.cmm` files in GHC's source (runtime, base, ghc-heap) and the generated `AutoApply.cmm`. Their new unique numbers are in GHC's
  order; the values can't be compared, because the exporter doesn't see which numbers GHC's parser for these files takes.

To find out where a wrong number comes from, `cmm looks FILE.cmm` writes the first group that has one, with all numbers counted from the
start of the group.

`cmm time FILE.cmm..` measures the passes alone. In `containers` they take 160 ns and 2,600 instructions for each statement they get.

## What is missing

- What `-g` adds, and the splitting of procedures at proc points, which only other targets need.
