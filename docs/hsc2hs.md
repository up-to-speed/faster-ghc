# hsc2hs: C's constants for Haskell

`src/hsc2hs` does what hsc2hs 0.68.10 does, the version in GHC 9.8.4: the same command line, and the same bytes in the Haskell
module, in the `_hsc.h` and `_hsc.c` files, and in the messages. A file takes 60 ms instead of 290 ms.

    blood build fhc.hsc2hs.main -o hsc2hs
    hsc2hs --cc=cc -o Clock.hs Clock.hsc

It can take the place of the program that GHC's script `hsc2hs-ghc-9.8.4` starts, and `bin/tools/hsc2hs` that of the script ([using.md](using.md#the-compiler-and-the-tools-without-cabal)). The template with the macros is inside the
program; a `template-hsc.h` in `../lib` beside it, in `$hsc2hs_datadir` or after `--template=` takes its place.

## Why it is faster

The original compiles a C program that prints the module, compiles and links a second file, and runs the result. The compiler knows
everything that such a program prints, so one call is enough: the port asks for the intermediate code (`-S -emit-llvm`) and
reads the arguments of the calls in `main`. If there is anything else in it, such as a call of `strlen` that isn't folded, a string in an
array that the program could change, a file that can't be compiled, or a template with other macros, the port does all that the original does, in the same order. The
messages come from there. All 131 files of the corpus that can be converted on macOS go the quick way.

| File | What it does | hsc2hs's module |
|---|---|---|
| `main.blood` | command line, names of the results | `Main.hs`, `Flags.hs` |
| `parse.blood` | splits a file into text and directives | `HSCParser.hs` |
| `c_code.blood` | writes the C program and the files for `#def` | `C.hs` |
| `run.blood` | the two ways to the module | `DirectCodegen.hs`, `UtilsCodegen.hs`, `Common.hs` |
| `compiled.blood`, `printf.blood` | what a compiled program would print | |
| `cross.blood` | `--cross-compile`, `--via-asm` | `CrossCodegen.hs`, `ATTParser.hs` |

`cross.blood` works as the original does, by trying one small program after the other.

`convert_all` does the work of several runs of hsc2hs inside another program and lets their compilers run at the same time. It
gives back the files instead of writing them, and nothing for a file that needs more than the quick way. Our cabal and fhc use it.

A package that names `hsc2hs` among its build tools gets the one from Hackage instead of GHC's. If that is version 0.68.10, too, fhc and
our cabal use the port in its place, and fhc doesn't even build the original: socket's 14 files take 0.9 s instead of 8.0 s.

## Tests

`tests/hsc2hs/run.sh` compares 143 commands with recorded results: directives, options, broken files, failing compilers,
cross compilation, arrays that change. With `--corpus` it also converts the 211 `.hsc` files of GHC's libraries and the packages from Hackage with both
programs (`corpus.py` says where they have to be), and 330 random ones. 80 files of the corpus are for Windows or lack a header; there the messages are compared,
and with `--no-compile` the C programs.

## What is different

- Options for the linker that are wrong go unnoticed when nothing has to be linked.
- The original can't deal with file names and `-D` values outside ASCII: it writes bytes that aren't UTF-8, or stops with
  `Char.intToDigit: not a digit`. The port writes them as they are.

As the original does, although it looks wrong: in cross-compilation mode text outside ASCII is encoded twice, so `é` becomes `Ã©`.
