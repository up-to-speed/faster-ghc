# Can Haskell builds be fast?

**Yes. An agent that opens a new worktree of Cubix can have it built in a second, and sees the effect of an edit in 0.2 to 2 seconds.** That takes a new build
chain, fhc, which is written in Blood and stands in for cabal and GHC. Its object and interface files are GHC's, byte for byte.

| Cubix, 138 modules, without optimization | cabal and GHC 9.8.4 | fhc |
|---|---|---|
| First build in a new checkout | 168 s | 5.7 s |
| The same in a new worktree, once another one is built | 168 s | 1 s |
| Function changed in `Cubix.Language.Info`, which most modules need | 111 s | 1.4 s |
| Function added to a module that no other one imports | 7.2 s | 0.2 s |
| Both test suites, built and run; the tests alone take 18 s | 54 s | 20 s |

([speed.md](speed.md) has all commands that Cubix's instructions name, and how this was measured.)

## Switch optimization off today

**One line makes our second project (74 modules, 155 packages) build in 59 s instead of 511 s, with the tools you have.** Its first build waits for GHC's optimizer: of the 200 s
that six of its modules take, 89 % go to the simplifier. Add this to `cabal.project.local`:

```
optimization: False
```

It applies to the project's own packages, not to its dependencies. Programs then run slower, which doesn't matter while agents edit, build and test. Nothing else changes, and deleting the
line brings the old behaviour back. Cubix has this line already.

## Below that, GHC is slow because it starts over

What is left at `-O0` isn't one slow part, so no flag removes it. GHC reads interface files again in each process, waits for clang to assemble each module, links with
150 libraries, and runs its passes over trees that are built anew each time. cabal waits for a whole package before it starts the next one. fhc does all this once, or in
parallel, or not at all ([speed.md](speed.md) lists each step with its gain).

**fhc replaces everything around the compiler too**, because at this speed the rest counts: cabal's planning, building and testing, the linker, the C preprocessor, `alex`,
`happy`, `hsc2hs`, `ghc-pkg` and `shake`. Each is compared with the original on recorded runs ([cabal.md](cabal.md), [alex.md](alex.md), [happy.md](happy.md), [shake.md](shake.md)).

## A compiler can write GHC's bytes and still be 12 times as fast

Compiling lens (85 modules, 31,200 lines) takes GHC 14.9 s at `-O0`. fhc's compiler, a port of GHC's own pipeline, takes 1.2 s on one thread. It is faster because it works on
arrays of numbers where GHC allocates trees, and because it reads each interface file once.

**"The same bytes" means the same as `ghc -O0 -c` in a process of its own.** In a longer process GHC numbers things on, and these numbers decide the names of local labels and
the order of some tables. So even GHC doesn't write the same object files twice, unless it is called in the same way ([exact.md](exact.md)).

The numbers are the hard part. GHC takes one whenever it makes a name, and because it is lazy, it often does so long after the line of code that asks for it. To get the same
object file, the port has to read each declaration of each interface file at the same moment as GHC.

**Every module that doesn't ask for `-O` itself has GHC's files.** That was checked on GHC's own compiler (804 of 812 modules), on the 34 other packages that come with
GHC (1,066 interfaces, 1,042 objects), and on 145 packages from Hackage (1,345 of 1,352 modules). GHC compiles the rest, most of which switch `-O` or `-O2` on. All 235
modules of Cubix, tests and benchmarks included, have GHC's object file. [exact.md](exact.md) has the state of each stage.

**A compiler that needn't write GHC's bytes is three times as fast again**: fhc has one, at 0.9 million lines a second on one core. We don't use it by default, because it prints no
warnings and compiles a whole project or nothing of it, and because the exact one is fast enough: it needs 0.1 s for an edit where this one needs 0.05 s.

## Blood is ready for this, with some care

Blood (github.com/anomalyco/blood, MIT licence) has been public since December 22. fhc is 285,000 lines of it, compiled with version 0.0.22.

What helped:

- **It builds fast.** Checking the 164,000 lines of the exact compiler takes 8 s, and an optimized build of all of fhc 15 s on 12 cores.
- **The checker finds most mistakes** that would be crashes in C: use after free, two writers of the same data, a case that was forgotten.
- **Programs are fast without tricks.** Arrays, small copied records and no garbage collector gave the speed above. Profile-guided builds would add 8 %.

What needed care:

- **Memory has no limit.** A loop that never ends filled the disk with swap and froze the Mac. All our programs now set macOS's own limit when they start.
- **Freed memory comes back late.** A compiler process that has compiled one huge module stays large, so all processes share one limit.
- **Its error messages can point to the wrong place.** A small change in one function was refused with an error in another file.
- **There is no debugger.** A development build prints where it crashed, and that has to do.
- **It will change.** The language is a pre-alpha, so the version is pinned in `tools/env.sh`.

## No other Haskell compiler can take GHC's place

| Compiler | Why not |
|---|---|
| MicroHs 0.18.3 | no type families, no data kinds, no Template Haskell, all of which Cubix and our second project use |
| BHC 0.2.35 | fails to parse the project's modules |
| Hazy | unfinished |
| THC | uses GHC's own front end, which alone takes most of the time that is left at `-O0` |

## What is left

- **Projects on other GHC versions:** fhc's compilers read the files of GHC 9.8.4 only. For others it drives GHC, which builds our second project in 4 s instead
  of the 59 s that cabal and GHC take without optimization.
- **Modules that switch optimization on for themselves**, 8 in GHC's own compiler. GHC compiles those.
- **The last messages:** some errors, such as a wrong `instance` or `deriving` clause, and a few rare warnings have no words in fhc yet ([messages.md](messages.md)). A module with one of these goes to GHC,
  which takes 0.2 to 1.4 s.
- **The time that tests run.** Unoptimized code is as slow as GHC's own: Cubix's unit tests take 21 s. There the cure was in the tests, not in the compiler: 27 lines bring them to 2.5 s
  ([cubix.md](cubix.md)).
