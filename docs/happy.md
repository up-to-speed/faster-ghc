# The parser generator

`src/happy` does what happy does, for versions 1.20.1.1, 2.0.2, 2.1.7 and 2.2: the same command line, and the same bytes in
the generated parser, the `-i` and `-p` files and the messages. It makes GHC's own parsers as GHC 9.8.4 ships them (happy
1.20.1.1 with `-agc --strict`).

    blood build fhc.happy.main -o happy
    happy --happy-version=1.20.1.1 -agc --strict Parser.y

`--happy-version=V` chooses the version; without it, 2.1.7. All other options are that version's own, `-l` for GLR
parsers included. The template files of all versions are inside the program. `-t DIR` and the variables `happy_datadir`
(before 2.0) and `happy_lib_datadir` (since) name other ones, as with the original.

`fhc --as-happy` is the same program, and `bin/tools/happy` starts it. fhc calls it when it builds packages that need happy (`src/packages`).

GHC's largest parser takes 7.5 ms; happy takes 1,350 ms.

## How it works

| File | What it does | happy's module |
|---|---|---|
| `main.blood` | command line, order of steps, messages | `Main.lhs` |
| `scan.blood`, `parse.blood`, `syntax.blood`, `directives.blood` | read the grammar file | `Lexer.lhs`, `Parser.ly`, `ParseMonad.hs`, `AbsSyn.lhs` |
| `expand.blood` | replaces rules with parameters by plain ones | `ParamRules.hs` |
| `mangle.blood`, `code.blood`, `attributes.blood` | number the symbols, check the rules and their code | `Grammar.lhs`, `AttrGrammar.lhs`, `AttrGrammarParser.ly` |
| `items.blood`, `states.blood`, `lookahead.blood`, `actions.blood` | the automaton and its conflicts | `First.lhs`, `LALR.lhs` |
| `pack.blood`, `output.blood`, `reductions.blood`, `state_text.blood` | the generated parser | `ProduceCode.lhs` |
| `glr.blood` | the generated GLR parser | `ProduceGLRCode.lhs` |
| `info.blood`, `pretty.blood`, `dump.blood` | the `-i` file, the `-p` file, `--ddump-...` | `Info.lhs`, `PrettyGrammar.hs`, `LALR.lhs` |
| `grammar.blood`, `templates.blood` | made by `tools/gen_lalr.py` and `tools/gen_templates.py` | `Parser.hs`, `data/` |

The module names are those of 1.20.1.1; since 2.0, the same code is in the package happy-lib.

The output has the numbers of all states and tokens, so these are the original's. The sets of tokens that can follow an
item aren't in the output, only what comes of them, so `lookahead.blood` computes them in its own way; that, and sets of
bits in place of lists, is where the time is saved. `--ddump-lookaheads` does show the sets, in the order in which happy
finds them, and `dump.blood` computes them again for that.

`src/haskell` has what alex and happy share: GetOpt, `show`, `reads`, the texts of IO errors, the packing of tables, and
the driver for the tables in `grammar.blood`. These tables are what happy 1.20.1.1 (without `-a`, `-g` and `-c`) makes of
`Parser.ly` and `AttrGrammarParser.ly` in happy-lib's `frontend/boot-src`: `OLD` reads grammar files before 2.1, `NEW` since.

A version that isn't listed yet needs its number in `version.blood`, its data files in `templates.blood`, and a look at
what changed in the modules above; the code compares versions wherever they differ.

## Tests

`tests/happy/run.sh` runs 1,312 cases for each version against recorded results: happy's own tests and examples, GHC's
parsers, broken files, command lines and random grammars with conflicts, precedence and unused rules. With originals from
`tests/originals.sh` it also tries new random grammars. With `GHC=PATH` it compiles some of the parsers and runs them.

## What is different

- happy adds a call stack to some errors ("internal error", "grammar does not fit in 16-bit representation"); the port
  doesn't.
- A rule used with ever larger arguments, as in `p(x) : p(q(x))`, keeps happy busy for ever; the port ends with a message.
- happy reads and writes files in the encoding of the locale; the port always uses UTF-8.
- happy 1.20.1.1 has no library file for `-l -d` without `-g`, so that is an error in both; the port's message names the
  file without a folder.

What happy gets wrong, the port gets wrong too: with GHC 9.8.4, the GLR parsers of 2.0.2 and 2.1.7 don't compile, and
those of 1.20.1.1 only do without `-g`.
