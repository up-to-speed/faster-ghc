# shake: Ninja files without Haskell

`src/shake` does what the program `shake` 0.19.8 does in a directory without a Shakefile: it builds what a Ninja file
describes. With `-j1` it runs the same commands in the same order. Output, exit status, error messages, reports and `.shake.database` are
the same too, so the two programs can take turns in one directory.

    bin/tools/shake -j8 -f build.ninja all

That is a script that starts `fhc --as-shake`; `blood build fhc.shake.main.main -o shake` makes a program of its own.

If there is a `Shakefile.hs`, the original has `runhaskell` interpret it, each time anew. Ours has `ghc` compile it as far as it has
changed, keeps the program in `~/.cache/fhc/shakefiles`, and runs that.

## How it works

A key is a file, or the list of files that one statement makes. The original has a closure for everything that waits for a key and
lets a pool of threads call them. Here each kind of waiting is a value (`Frame`, `Scan`, `Task` in `engine.blood` and
`tasks.blood`), and one thread decides everything. Others only start when a command has to run, so a build with nothing to do never has
more than one. It first asks for the state of all files that the last run knew, several at a time.

The database stays in memory as it is in the file; each key has the place of its record there. Only what a run needs is decoded.

| File | What it does | shake's module |
|---|---|---|
| `ninja.blood` | reads Ninja files and evaluates them on the way | `Development.Ninja.{Lexer,Parse,Env}` |
| `tables.blood`, `statement.blood` | which statement makes a file; runs it | `Development.Ninja.All`, `General.Makefile` |
| `engine.blood`, `tasks.blood` | what is out of date, what waits for what | `Core.{Build,Pool,Action}`, `Rules.{File,Files}` |
| `commands.blood`, `kernel.blood` | runs commands, stops them | `Command`, `General.{Process,FileLock}` |
| `store.blood`, `values.blood` | the database, the states of files | `Core.Storage`, `FileInfo` |
| `errors.blood` | the original's messages, with the places in its source | `Errors`, `Core.Types` |
| `report.blood`, `page.blood` | `--report` | `Profile`, `General.Template` |
| `options.blood`, `program.blood`, `run.blood`, `voice.blood` | options, a run from start to end, what is printed | `Args`, `Options`, `Core.Run` |

## What differs

- `--share`, `--lint-fsatrace`, `--lint-watch`, `--demo` and `--progress=record` or `=replay` are refused with a message.
- `--compact`, `--progress`, `--storage`, `--timings` and `--flush` are accepted and change nothing. `-d` and `-VV` print what `-V` does.
- If a run was killed while it wrote the database, the original leaves a hole in the file and loses what it writes behind it. Ours
  writes the file anew.
- `--abbrev==x`, which replaces nothing by something, never ends in the original.

## Tests

`tests/shake/run.sh` compares 310 commands in 9 made-up projects with recorded answers: output, exit status, all files, and the database
without its times. The cases cover changes of every kind, failing commands, circles, damaged databases, `--lint`, and the
Ninja files of shake's own test suite.

`tests/shake/original.sh` builds the original, and `run.sh --again CASE` records what it does. `random_graphs.py` needs it as well: it makes
random projects, changes files and statements at random, and compares each run.

`tests/shake/suite.sh SHAKE-TEST SOURCE` runs shake's own test suite, a case at a time. Built with fhc, all 45 cases end as they do built with GHC:
43 pass, and `errors` and `manual` fail in both.
