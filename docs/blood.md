# What 340,000 lines of Blood taught us

**Blood suits a compiler: ours is 12 times as fast as GHC, and in five days of tests macOS logged one crash of it, a recursion that used up its stack.** The price is a young toolchain.
Pin its version, limit the memory of your programs yourself, and touch the types that everything uses as seldom as you can.

Blood ([github.com/anomalyco/blood](https://github.com/anomalyco/blood)) is a compiled language without a garbage collector. As in Rust, its checker proves that no program uses memory that
is gone. As in few other languages, a function's signature also says which files, clocks and processes it may touch. This page is about version 0.0.22.

## Numbers in place of pointers made it fast, and pleased the checker

A compiler works on trees. In GHC each node is an object on the heap. In fhc a node is a row in an array, and what points to it is the row's number:

```blood
@derive(Copy, Eq, Hash)
pub struct Expr { pub id: u32 = 0 }

@derive(Copy)
pub enum ExprNode { Var { v: Var }, App { fun: Expr, arg: Expr }, … }

pub struct Store { pub exprs: Vec<ExprNode>, pub types: Vec<TyNode>, … }
```

- **It is fast**, because a new node is a few bytes at the end of an array, and nobody has to find out later whether it is still needed. Compiling lens takes 1.2 s on one thread; GHC takes 14.9 s.
- **The checker has little to object to.** Somebody who holds a view of a node may not change the array meanwhile. Somebody who holds its number may.
- **Threads need no locks.** Each module that is compiled has a `Store` of its own, and it goes away in one step.

## Effects stay at the edge

**Of the compiler's 12,700 functions, 300 declare an effect**, and half of those only that they may have a splice run. The checker guarantees that the others read no file and start no
program. Whoever wants to know what a build depends on outside of its sources has 300 places to look at.

A test can replace such a service. This one runs fhc's C preprocessor on files that exist only in memory:

```blood
test "modules that share a preparation see its macros and not each other's" {
    provide { std.sys.MemFs } {
        std.sys.Fs.write_atomic("/all.h", "#define SHARED 1\n")?
        let p = prepare(Options { path: "", defines: ["GIVEN=2"], headers: ["/all.h"] })
        …
        assert p.run("GIVEN\n", "/C.hs").text == std.bytes.of_str("2\n\n")
    }
}
```

C functions come in the same way. Five files of fhc declare some, such as `fn getpid() -> i32 = "getpid";`, and whoever calls them says so.

The price: if a function deep in the driver needs the clock for the first time, each of its callers has to say so, too, and the checker names them one layer at a time.

## The checker's refusals have standard answers

These six came up again and again. Each message names both places and mostly what to write instead.

| You write | The checker says | What works |
|---|---|---|
| `out.push(word[1..])` | the callee keeps this argument | `out.push(word[1..].clone())` |
| `rename(mut m, m.imports[0])` | argument 2 uses the same place argument 1 lends `mut` | copy the text into a variable first |
| `for i in m.imports { m.imports.push(…) }` | cannot mutate `m` while iterating over it | go over the indexes, or over a copy |
| `if c { return }` while a file is open | linear value `f` must be consumed before scope exit | close it on every way out |
| `let twice = { x => x * 2 }` | a closure is second-class | a function; closures only go straight into a call |
| `std.sys.Clock.wall()` in a function without `needs` | this call needs `std.sys.Clock` | add it to the signature, and to those of the callers |

## After a central change, build from nothing

Blood checks all 340,000 lines of fhc in 49 s and makes an optimized build in 64 s, both from nothing, on 12 cores that ran at 2.5 of their 4.5 GHz because the Mac was on battery.

**But after a change in a file that most others use, Blood checks again all that depends on it, in one thread.** That took us 3 to 10 minutes. So delete `.blood` before such a build, as `tools/build.sh` does; then
all processors work. A build from nothing takes 12 GB of memory on a Mac with 48 GB. Blood starts one thread for every 2 or 3 GB that the machine has, so it takes less on a smaller one.

- **New functions belong in new files**, so that such changes are rare.
- **Copies of source files need another ending.** Blood reads every `.blood` file below the package's folder, build output included, and refuses the second declaration of a name.
- **Two builds in one folder end each other**, so take turns.
- **The cache grows without end.** `blood cache prune --max-gb 3` cuts it back. Never delete single files in `.blood` by hand.

## A program has to know its limits itself

- **Memory has no limit.** A loop that never ends filled the disk with swap and froze the machine. macOS takes a limit only for a program that is being started, so fhc starts itself once more
  in the same process, with a limit and with the largest stack that macOS allows, 64 MB: a compiler recurses deeply (`src/limit.blood`).
- **Freed memory comes back late.** A process that has compiled one huge module stays large, so all compiler processes share one limit.
- **A program's reader can go away.** A program that was started with `reset_sigpipe` ends without a word when it writes to a closed pipe. `std.sys.Process.ignore_sigpipe()` turns that into an error that
  the program can handle.

## What is missing

- **A debugger.** A failed check names the expression and its values, and a development build prints where it was. For all else we print.
- **The right place in some messages.** A small change in one function was sometimes refused with an error in another file.
- **A version that lasts.** Blood had a release a day from December 23 to 28, most of them with changes that break programs; 0.0.24 brought 135 rules for its tool that rewrites sources. We
  stay with 0.0.22 (`tools/env.sh`) until a newer one brings something that we need.

**Coding agents get along with it.** The toolchain has a manual for them (`share/skill`: the language, errors, traps, examples) and the signatures of its whole library in one file of 7,000 lines,
so an agent can look up what it can't know from its training.
