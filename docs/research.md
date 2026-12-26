# Can Haskell builds be fast?

**Yes. GHC's optimizer causes most of the wait, and you can switch it off today.** A new build chain written in Blood takes the rest: it builds
our second project in 0.3 s instead of 511 s.

| our second project: 74 modules, six programs | First build | One type changed |
|---|---|---|
| As the project is set up | 511 s | 206 to 270 s |
| The same cabal and GHC without optimization | 59 s | not measured |
| fhc | 0.3 s | 0.2 s |

## Your agents wait for GHC

The compiler is most of what an edit waits for.

The time goes to the optimizer. Six modules of one of its components show it:

| What GHC does | Time |
|---|---|
| `-O1`, cabal's default | 200.8 s, of which the simplifier takes 89 % |
| `-O0` | 18.5 s |
| `-O0 -dynamic -j4` | 7.9 s |
| `-fno-code`: only reading, renaming and type checking | 17.8 s |

## Switch optimization off today

Add one line to `cabal.project.local` in each project that agents work on:

```
optimization: False
```

It applies to the project's own packages, not to its dependencies. Programs then run slower, which doesn't matter while agents edit, build and test. Nothing else changes, and deleting the
line brings the old behaviour back.

## Below that, GHC is slow because it starts over

What is left at `-O0` isn't one slow part, so no flag removes it. GHC reads interface files again in each process, waits for clang to assemble each module, links with
150 libraries, and runs its passes over trees that are built anew each time. fhc does all this once, or in parallel, or not at all ([speed.md](speed.md) lists each step with its gain).

**fhc replaces everything around the compiler too**, because at this speed the rest counts: cabal's planning, building and testing, the linker, the C preprocessor, `alex`,
`happy`, `hsc2hs` and `ghc-pkg`. Each is compared with the original on recorded runs ([cabal.md](cabal.md), [alex.md](alex.md), [happy.md](happy.md)).

**It has two compilers.** The first was written for speed: 0.9 million lines a second on one core. It reads the interfaces of packages that GHC compiled, and its programs
link with them. The second is a port of GHC's own pipeline, stage by stage, and writes the same bytes.

## A compiler can write GHC's bytes and still be 12 times as fast

Compiling lens (85 modules, 31,200 lines) takes GHC 14.9 s at `-O0`. The port takes 1.2 s on one thread. It is faster because it works on arrays of numbers where GHC allocates
trees, and because it reads each interface file once.

**"The same bytes" means the same as `ghc -O0 -c` in a process of its own.** In a longer process GHC numbers things on, and these numbers decide the names of local labels and
the order of some tables. So even GHC doesn't write the same object files twice, unless it is called in the same way ([exact.md](exact.md)).

The numbers are the hard part. GHC takes one whenever it makes a name, and because it is lazy, it often does so long after the line of code that asks for it. To get the same
object file, the port has to read each declaration of each interface file at the same moment as GHC.

**Every module that doesn't ask for `-O` itself now has GHC's files.** That was checked on GHC's own compiler (804 interfaces, 744 objects), on the 34 other packages that come with
GHC (1,066 and 1,042) and on 144 packages from Hackage (1,338 and 1,336). Left are 8 modules of the compiler, 6 of the other packages and 7 from Hackage: GHC compiles those, most of
them because they switch `-O` or `-O2` on. [exact.md](exact.md) has the state of each stage.

## Blood is ready for this, with some care

Blood (github.com/anomalyco/blood, MIT licence) has been public since December 22. fhc is 257,000 lines of it, compiled with version 0.0.22.

What helped:

- **It builds fast.** Checking the 150,000 lines of the exact compiler takes 8 s, a development build 20 to 70 s, an optimized one about 100 s.
- **The checker finds most mistakes** that would be crashes in C: use after free, two writers of the same data, a case that was forgotten.
- **Programs are fast without tricks.** Arrays, small copied records and no garbage collector gave the speed above. Profile-guided builds would add 8 %.

What needed care:

- **It has no threads in 0.0.22.** fhc runs processes side by side.
- **Memory has no limit.** A loop that never ends filled the disk with swap and froze the Mac. All our programs now set macOS's own limit when they start.
- **Its error messages can point to the wrong place.** A small change in one function was refused with an error in another file.
- **There is no debugger.** A development build prints where it crashed, and that has to do.
- **It will change.** The language is a pre-alpha, so the version is pinned in `tools/env.sh`.

## No other Haskell compiler can take GHC's place

| Compiler | Why not |
|---|---|
| MicroHs 0.18.3 | no type families, no data kinds, no Template Haskell, all of which our second project uses |
| BHC 0.2.35 | fails to parse the project's modules |
| Hazy | unfinished |
| THC | uses GHC's own front end, which alone takes most of the time that is left at `-O0` |

## What is left

- **Projects on other GHC versions:** fhc's compilers read the files of GHC 9.8.4 only. For others it drives GHC, which builds our second project in 4 s instead
  of the 59 s that cabal and GHC take without optimization.
- **The last warnings:** the exact compiler has no words for a few rare ones, most of them about rules (`docs/messages.md`), so a module with one of these goes to GHC. The fast
  compiler prints no warnings at all.
- **The last modules:** typed splices, annotations, static pointers, and modules that switch optimization on for themselves.
