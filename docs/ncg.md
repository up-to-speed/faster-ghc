# The native code generator

`fhc.exact.ncg` turns raw Cmm into calls of [the assembler](asm.md). The object files are the ones GHC 9.8.4 writes for
macOS and Linux on arm64, byte for byte, for static and for shared libraries. [Intel's processors](#intels-processors) have a generator of their own. It is a port of `GHC.CmmToAsm`: GHC's output depends on
the order in which it numbers registers and goes through sets of them, so the port does the same work in the same order.

## Using it

```blood
let n = fhc.exact.ncg.Ncg.new(fhc.exact.ncg.Config { this_module, external_dynamic_refs: false }, names)
let asm = fhc.exact.asm.Asm.new(fhc.exact.asm.Options {})
// for each group, in order
n.group(mut asm, mut labels, mut uniques, mut g)?
let object = asm.finish()?
```

`external_dynamic_refs` is GHC's `-fexternal-dynamic-refs`, which `-dynamic` turns on. `group` fails with `Refused` where
GHC would stop as well. `finish` fails when an instruction doesn't exist. GHC's code generator can ask for
such instructions; clang refuses them then.

## The steps

| File | Does | GHC |
|---|---|---|
| `ncg.blood` | goes through the declarations and hands out uniques | `CmmToAsm.hs` |
| `prepare.blood` | puts STG's registers in machine registers, folds constants | `cmmToCmm`, `fixStgRegisters` |
| `select.blood` | picks instructions, with a virtual register for each value | `AArch64/CodeGen.hs` |
| `liveness.blood` | finds each register's last use, orders the blocks | `Reg/Liveness.hs` |
| `graph.blood` | strongly connected components in GHC's order | `Data/Graph/Directed.hs` |
| `linear.blood` | assigns machine registers in one pass, spills, moves values at jumps | `Reg/Linear.hs` and below |
| `layout.blood` | puts the blocks in their final order, drops jumps to the next block, helps branches over more than a megabyte (`makeFarBranches`) | `BlockLayout.hs`, `AArch64/CodeGen.hs` |
| `emit.blood` | prints into the assembler | `AArch64/Ppr.hs` |

Constant folding is shared with the Cmm passes: `fhc.exact.cmm.Group.fold` in `src/exact/cmm/opt.blood` (`GHC.Cmm.Opt`). With `-O` those have done it already, and
`Config.constant_folding` is off.

## Intel's processors

`src/exact/ncg/x64` does the same for x86-64, on macOS and Linux. It is a port of `CmmToAsm/X86` in the same steps, so its files have the same names as those above, and these differ:

| File | Does | GHC |
|---|---|---|
| `ins.blood` | the instructions, which registers each reads and writes, and how a virtual register becomes a real one | `X86/Instr.hs` |
| `calls.blood` | calls of C functions and what GHC does with such a call itself (`popcnt`, `memcpy`, atomic operations) | `X86/CodeGen.hs` |
| `cfg.blood`, `layout.blood` | which jumps lead where, and the final order of the blocks | `CFG.hs`, `BlockLayout.hs` |
| `emit.blood`, `encode.blood` | the assembler's calls and the bytes of each instruction, chosen as clang and GNU's assembler choose them | `X86/Ppr.hs` |
| `print.blood` | the text that GHC would write, for the tests | `X86/Ppr.hs` |

**It works at `-O0`. GHC compiles modules with `-O` for these processors.** There, and only there, GHC then orders the blocks by how likely it thinks each jump is, which isn't ported. Modules that may
use newer instructions (`-msse4.2`, `-mavx`, `-mbmi2` and the like) go to GHC, too.

`tests/ncg/x64.py` compares the text with GHC's, and `tests/ncg/x64_objects.py` the object files with those of clang or GNU's assembler, for GHC's dumps of real modules and for random Cmm.

## Uniques

The names of local labels contain unique numbers from one counter for the whole run, so every number GHC takes counts,
also those for registers that never appear in the output. `group` takes them all in GHC's order. The labels of some strings
get their number only when the code generator first looks at them, because GHC's earlier stages are lazy: constructor names
and large bitmaps (tag `i`, all at the start of the group), which `fhc.exact.cmm.Passes` therefore numbers last, and the strings of
`unpackCString#` closures (tag `c`, after the split for the group's first declaration), which `group` numbers itself
(`Labels.look_at_decl`).

## Checks

`tests/ncg/run.sh` compares a stored module. `run.sh --ghc 100` also compiles modules with GHC and compares files of
random Cmm that use every operation at every width; it takes about 10 s and needs GHC 9.8.4.

During development, `ncg --compare` said for every group of every module that object and unique count are GHC's:

- 1,332 modules of 140 Hackage packages compiled statically, and 1,246 compiled with `-dynamic`
- more than 2,000 files of random Cmm

Objects of modules with C parts (`foreign import capi`) have the C compiler's object linked in by `ld -r`; the tool lists
them as `merged` and doesn't compare them.
