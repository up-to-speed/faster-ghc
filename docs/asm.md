# The assembler

`fhc.exact.asm` turns what GHC's code generator emits into the object file GHC gets from its assembler, byte for byte,
without starting a process: Mach-O as clang 19.1.7 writes it, and ELF as GNU's `as` 2.40 does. Code generation calls a
builder; `.s` files for macOS go through a text front end to the same builder.

## The builder, for the code generator

Types in `src/exact/asm/instr.blood`, functions in `src/exact/asm/builder.blood`. One call stands for one printed line or
operand form, and the calls must come in the order GHC prints the lines, because the order in which labels are first
mentioned is the order of the symbol table.

```blood
let a = fhc.exact.asm.Asm.new(fhc.exact.asm.Options {})
a.name(1, "_A_f_info")                          // once per label, before its first mention, as printed
a.section(.Text)                                // pprSectionAlign: the directive and .balign 8
a.int(.W64, 8589934607)                         // .quad 8589934607
a.lit(.W32, .LabelDiffOff { label: 2, base: 1, by: 0 })  // .long _Lu1_srt-(_A_f_info)+0
a.global(1)                                     // .globl _A_f_info
a.label(1)                                      // _A_f_info:
a.block(7)                                      // Lc1dQ:
a.instr(.Sub(fhc.exact.asm.op_reg(.W64, 15), fhc.exact.asm.op_reg(.W64, 20), fhc.exact.asm.op_imm(16)))
a.instr(.Bcond(.Ult, .Block { block: 8 }))      // b.lo Lc1dR
a.instr(.Ldr(fhc.exact.asm.op_reg(.W64, 23), .Label { label: 3 }))   // adrp + add, two lines
let object = a.finish()?                        // Vec<u8>
```

| GHC | Here |
|---|---|
| `Instr`, `Operand`, `Cond`, `ExtMode`, `ShiftMode`, `Target`, `FMASign` | the same names in UpperCamel |
| `RealRegSingle i` | `i`; the zero register (-1) is `ZERO`; virtual registers may use `FIRST_VIRTUAL` and up |
| `CLabel` | a `label` number of yours, dense from 1; two labels with one name become one symbol |
| `BlockId` | a `block` number of yours, dense from 1, counted separately; it has no name |
| `LDR` of `ImmCLbl`/`ImmIndex` | `Ldr` of `.Label`/`.LabelOff`, or `.Got`/`.GotOff` when `isForeignLabel` or `dynamicLinkerLabelInfo` holds |
| `OpImm (ImmDouble 0)` | `.Reg` with register `ZERO` |
| `pprDataItem` | `Asm.int` (numbers and the bits of floats), `Asm.lit` (labels) |
| `CmmString`, `CmmFileEmbed`, `CmmUninitialised` | `Asm.string`, `Asm.file_embed`, `Asm.space` |

Nothing needs printing for `.ident`, `.type`, `.size` or comments. Anything the assembler would refuse makes `finish` fail.

## Kinds of object files

The builder keeps sections, labels and references; `Options.target` says for whom. `encode.blood` has arm64's instructions and `x64.blood` how those of x86-64 grow and shrink with the distances of
their jumps (their bytes come from `src/exact/ncg/x64/encode.blood`). `macho.blood` and `elf.blood` write the file. What differs is in them, for example:

- ELF keeps what is added to an address beside the reference (`.rela.text`), Mach-O in the code itself or in a second entry.
- GNU's assembler lists a section's own symbol on x86-64 only if a reference needs it, on arm64 always.
- On x86-64 it lists the references of jumps after all others, clang in the order of the code.

`join.blood` puts the parts of a module that several threads have generated into one file.

## As a program

`fhc --assemble` takes the arguments GHC gives clang to assemble a file, and `src/exact/asm/tool` is the same as a program
of its own (`ghc -pgma`). The driver's GHC server uses it with GHC 9.6 and 9.8. What it can't read it passes on to clang:
that is how GHC 9.10's `movz` works for now.

It assembles 400 MB of text a second. The largest file in the tests, 5.6 MB, takes 0.02 s; clang takes 1.5 s. Reading the
text is 70% of that. The builder alone needs 15 ns for each line GHC would have printed. `asmtool --time FILE.s..` measures both:
it records the calls that the files stand for and makes them again without reading.

## Tests

What follows is about macOS on arm64. For the others `tests/ncg/x64_objects.py` compares whole files, and `tests/packages/snapshot.py --compare` does so for the modules of real packages.

`tests/asm/run.sh` compares objects with clang's byte for byte: a module from GHC and a file with every instruction form.
Given clang 19.1.7 it also compares files of random instructions. During development it was also run on everything GHC
printed for 32 Hackage packages with `-O0` and 17 with `-O1`: all 1,326 objects came out identical.
