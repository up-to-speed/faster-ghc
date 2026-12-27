# The lexer generator

`src/alex` does what alex does, for every version from 3.2.7 to 3.5.4.2: the same command line, and the same bytes in the
generated lexer, the `-i` file and the messages. It makes GHC's own lexers as GHC 9.8.4 ships them (alex 3.2.7.1 with
`-g --latin1`; `-g` for genprimopcode's).

    bin/tools/alex --alex-version=3.2.7.1 -g Lexer.x

That is a script that starts `fhc --as-alex`; `blood build fhc.alex.main -o alex` makes a program of its own.

`--alex-version=V` chooses the version; without it, 3.5.4.2. All other options are that version's own. The template files
of all versions are inside the program. `-t DIR` and the variable `alex_datadir` name other ones, as with the original.

GHC's largest lexer takes 3.5 ms, 2 of them to start a process; alex takes 80 ms.

## How it works

| File | What it does | alex's module |
|---|---|---|
| `main.blood` | command line, order of steps, messages | `Main.hs` |
| `scan.blood`, `parse.blood` | read the specification | `Scan.x`, `Parser.y`, `ParseMonad.hs` |
| `charset.blood` | sets of characters, and their bytes in UTF-8 | `CharSet.hs`, `UTF8.hs`, `Data.Ranged` |
| `nfa.blood`, `dfa.blood`, `minimize.blood` | the automata | `NFA.hs`, `DFS.hs`, `DFA.hs`, `DFAMin.hs` |
| `tables.blood`, `output.blood`, `scheme.blood` | the generated lexer | `Output.hs`, `AbsSyn.hs` |
| `info.blood` | the `-i` file | `Info.hs` |
| `grammar.blood`, `templates.blood` | made by `tools/gen_lalr.py` and `tools/gen_templates.py` | `Parser.hs`, `data/` |

States keep the original's numbers, because they are in the output. The order in which alex's minimizer ends up with its
classes decides them, so `minimize.blood` follows the original's walk over its lists without moving anything.
`src/haskell` has what alex and happy share: GetOpt, `show`, `reads`, the texts of IO errors, and the driver for happy's
tables.

A version that isn't listed yet needs its number in `version.blood`, its data files in `templates.blood`, and a look at
what changed in `src/`; the code compares versions wherever they differ.

## Tests

`tests/alex/run.sh` runs 441 cases for each of 14 versions (3.5.4.1 was withdrawn and can't be built) against recorded
results: alex's own tests and examples, GHC's lexers, broken files, command lines and random specifications. With
originals from `tests/originals.sh` it also tries new random specifications.

## What is different

- After an error, alex leaves as much of the `-i` file as had been written in blocks of 8 KB; the port leaves it empty.
- With `-g`, a lexer with more than 32,768 states is an error in both; alex's message goes on with a call stack.
