# Interface format

fhc keeps everything it needs to know about compiled code in one binary format. The dependency
database (`deps.fdb`) holds every package a project depends on, exported once from GHC's own
interface files by `helper/Export.hs`. Each module fhc compiles gets a small file of the same
format. The type checker therefore has one way to look things up, and reads both in place:
nothing is parsed at startup.

`helper/Export.hs` writes the tables; `fhc.db.build_index` adds the lookup tables to its output.

    cd helper && ghc -O1 -dynamic -threaded "-with-rtsopts=-A64m -n4m -G3" -package ghc .. Export.hs -o export
    export --libdir "$(ghc --print-libdir)" --package-db DB.. --unit ID.. --out raw.db
    dbdump index raw.db deps.fdb

base, ghc-prim, ghc-bignum and template-haskell are always included, and so is everything the
units depend on. `--onto deps.fdb` starts from a finished database and reads only the packages it lacks. The packages it has keep
their places, and they stay even if nobody asks for them. `tools/oracle/check_db.sh` compares the result with GHC's own data and with the
compiled libraries.

All values are little-endian `u32`s unless stated otherwise. "List at `x`, n" means n consecutive
words of the WORDS section starting at index `x`. Index 0 of every table is a dummy record, so 0
always means "none". Reserved fields are 0.

## References

A reference (`Ref`) names an entity: a function, constructor, type, class, pattern synonym.

| Bits | Meaning |
|---|---|
| 0 | none |
| bit 31 set | an entity of a home module: bits 30..18 are the module's index in the build, bits 17..0 the entity's index in that module's ENTS |
| bits 31..30 = 01 | a local variable of the module being compiled; never appears in a file |
| otherwise | an index into the dependency database's ENTS |

Home module indexes stay the same for the life of a build directory, so files on disk stay valid.

## File

| Word | Meaning |
|---|---|
| 0 | magic `0x49434846` (`FHCI`) |
| 1 | format version, now 1 |
| 2 | number of sections |
| 3.. | per section: byte offset (a multiple of 8), number of records |

Sections, in this order. The exporter writes 0 to 15; `src/db/index.blood` adds the lookup tables
after them. Spare bytes may follow a section's records, so a file under construction is readable at
every moment (`fhc.db.Writer`).

| # | Section | Record |
|---|---|---|
| 0 | STR_OFF | byte offset of string i in STR; one extra entry at the end |
| 1 | STR | bytes, UTF-8, no terminators; string 0 is empty; the count is the number of bytes |
| 2 | WORDS | one word |
| 3 | TYPES | 4 words, below |
| 4 | UNITS | 6 words |
| 5 | MODULES | 12 words |
| 6 | EXPORTS | 4 words |
| 7 | ENTS | 8 words |
| 8 | IDS | 9 words |
| 9 | TYCONS | 16 words |
| 10 | DATACONS | 20 words |
| 11 | CLASSES | 13 words |
| 12 | INSTS | 12 words |
| 13 | FAM_INSTS | 11 words |
| 14 | PATSYNS | 15 words |
| 15 | COMPLETES | 3 words: list of constructor refs, count, type constructor ref or 0 |
| 16 | STR_HASH | 2 words: string, its hash |
| 17 | EXPOSED | 3 words: module name (string), unit, module |
| 18 | EXPORT_HASH | 2 words: name * 2 + (1 for a type or class), export |
| 19 | ENT_HASH | 1 word: entity, hashed by name and module |
| 20 | HEADS | 4 words: class or family Ref, key, first entry, how many |
| 21 | HEAD_ENTRIES | 1 word: an index in INSTS or FAM_INSTS |

Identical strings, types and lists are stored once.

## Types

`[tag | flags << 8, a, b, c]`. Children always come before their parents.

| Tag | Type | a | b | c |
|---|---|---|---|---|
| 1 | Con: a type constructor applied to 0 or more arguments | Ref | args: list of types | count |
| 2 | App: any other application | function | argument | |
| 3 | Fun: `a -> b` | argument | result | multiplicity type, 0 for `Many` |
| 4 | Qual: `p => t` | predicate | body | |
| 5 | ForAll | binders | count | body |
| 6 | Param: a variable of the entity's telescope | index | | |
| 7 | Bound: a variable of an enclosing ForAll | ForAlls between here and its own | index | |
| 8 | NumLit | low 32 bits | high 32 bits | |
| 9 | StrLit | string | | |
| 10 | CharLit | code point | | |

- An App's function is never a Con, except when a type family or synonym has more arguments than
  its arity: `F a b` with a one-parameter `F` is `App(Con(F,[a]), b)`.
- A partly applied `(->)` is a Con with the entity `FUN` and its visible arguments, leaving out
  `Many`: `(->) r` is `Con(FUN, [r])`.
- **Kind arguments are left out.** Con lists only the arguments a user writes, as
  `filterOutInvisibleTypes` gives them, and casts and coercions are dropped.
- Synonyms stay unexpanded, except that `TYPE LiftedRep` is written as the entity
  `GHC.Types.Type`, and `CONSTRAINT LiftedRep` as `GHC.Types.Constraint`. Those two are primitive
  types here, not synonyms, so ordinary kinds never need expanding.
- Promoted constructors are Cons whose Ref is the data constructor.
- `a ~# b` appears as the entity `GHC.Prim.~#`.
- The kinds of a ForAll's binders are inside its scope: `Bound(0, i)` there is its own binder i.
- flags (the exporter leaves them 0; `index.blood` fills them in): 1 mentions a Param; 2 mentions a
  Bound from outside this node; 4 mentions a synonym or type family; 8 has a ForAll or Qual inside.
  The bits above say how many enclosing ForAlls the node's Bounds reach (`TyNode.reach`).

A **telescope** is a list of binders, 3 words each: name (string), kind (type), and
`visibility | role << 4`. Visibility: 0 inferred, 1 specified, 2 required. Role: 1 nominal,
2 representational, 3 phantom, 0 when it doesn't apply. `Param(i)` is binder i. The kind of a
binder may mention any Param of its telescope.

For type constructors and classes the visible parameters come first, so that `Param(i)` is
argument i of a Con; the invisible kind variables follow.

## Records

**UNITS**: unit id (`aeson-2.2.3.0-1234`), package name, version (strings); exposed modules: list
of pairs (module name string, module index), count of pairs; the unit's name inside GHC (string),
which symbols and Template Haskell names use and which differs only for wired-in packages (`base`).
Re-exported modules appear in the list of the unit that re-exports them.

**MODULES**: name, unit index, symbol prefix (string: `base_GHCziBase_`), flags (1 = in its unit's
exposed list, 2 = declares orphan instances), first export, export count, orphan modules it can
see: list of module indexes, count; deprecation text; 0; its first slot in EXPORT_HASH and its
number of slots less one. In a home module's file, which has one module, orphan modules that are
home modules are listed as `0x8000_0000 | number`.

**EXPORTS**: name (string), Ref, parent Ref (the type or class it was exported under) or 0,
namespace as in ENTS. A type and what was exported with it are consecutive, the type first.

**ENTS**, one per entity:

| Word | Meaning |
|---|---|
| 0 | name (string): `map`, `:|`, `$fShowInt`, `Tuple2` |
| 1 | `kind | namespace << 8 | flags << 16` |
| 2 | defining module (index in MODULES) |
| 3 | index of its record in IDS, TYCONS, DATACONS or PATSYNS |
| 4 | parent Ref: a constructor's or field's type (for a data instance, the family), a pattern synonym field's pattern synonym, a method's or associated type's class |
| 5 | fixity: 0 when not declared, else `precedence + 1 | direction << 8` (0 left, 1 right, 2 none); `(->)` has precedence -1 |
| 6 | deprecation text: `D` for a DEPRECATED pragma or `W` for a WARNING, then the message; lines are separated by line breaks |
| 7 | its name in object code, when that isn't word 0: fields are `$fld:MkT:x`; else 0 |

Kinds: 1 Id, 2 type constructor or class, 3 data constructor, 4 pattern synonym.
Namespaces: 1 variable, 2 data constructor, 3 type or class, 4 record field.
Flags of a record field: 1 its module has `NoFieldSelectors`, 2 it can't be used as a function
because its type mentions an existential variable.
A symbol in object code is the module's symbol prefix, then the z-encoded name (`World.symbol`).

Tuple and sum types have the same Refs in every dependency database, because GHC keeps renaming
them (the unboxed pair is `GHC.Prim.(#,#)` in 9.8 and `GHC.Types.Tuple2#` in 9.10). Use
`fhc.db.boxed_tuple(n)`, `unboxed_tuple(n)`, `constraint_tuple(n)`, `unboxed_sum(n)`, and
`Iface.first_con` for the constructor:

| Entities | Types |
|---|---|
| 1 to 64 | boxed tuples with 0 and 2 to 64 parts |
| 65 to 129 | unboxed tuples with 0 to 64 parts |
| 130 to 193 | constraint tuples with 0 and 2 to 64 parts |
| 194 to 200 | unboxed sums with 2 to 8 alternatives |

The `TyCon` values that evidence for `Typeable` is built from have no entity. The one for type `T`
is the closure `$tcT` of T's module, and the one for a promoted constructor `K` is `$tc'K`. Those of
GHC.Prim's types are in GHC.Types. Synonyms, families, constraint tuples and unboxed tuples with
two or more parts have none.

**IDS**

| Word | Meaning |
|---|---|
| 0 | its Ref |
| 1, 2 | telescope, count: the leading `forall`s |
| 3 | the rest of the type |
| 4 | flavour: 0 plain, 1 record selector, 2 class method, 3 dictionary function, 4 primop, 5 foreign call, 6 default method, 7 always replaced by its definition, below, 8 pattern synonym matcher or builder |
| 5 | 2: position in the class's method list. 1: list of constructor Refs that have the field, preceded by their count. |
| 6 | arity as GHC compiled it: how many arguments a direct call takes, counting zero-width ones. 0 for a value, and for a function whose module was compiled without optimization, because its interface doesn't tell: call those through `stg_ap_*`. |
| 7 | list of `arity` rep codes, or 0 when the arity is 0 |
| 8 | rep of the value itself: 0 for anything lifted |

Rep codes: 0 pointer, 1 64-bit integer or address, 2 I8, 3 I16, 4 I32, 5 U8, 6 U16, 7 U32,
8 Double, 9 Float, 10 zero-width, 11 anything else (vectors, sums).
Unboxed tuple arguments are flattened, as GHC does.

A primop has no symbol. The function of the same name in `GHC.PrimopWrappers` can stand for it as a
value; only `tagToEnum#` and the vector operations have none. Flavour 7 is `coerce`, `seq`,
`leftSection`, `rightSection`, `nullAddr#`, `void#`, `realWorld#` and `proxy#` of GHC.Prim,
`GHC.Magic.oneShot` and `Unsafe.Coerce.unsafeCoerce#`.

**TYCONS**

| Word | Meaning |
|---|---|
| 0 | its Ref |
| 1 | flavour: 1 data, 2 newtype, 3 synonym, 4 class, 5 open family, 6 closed family, 7 data family, 8 primitive, 9 instance of a data family, 10 unboxed tuple, 11 built-in family (`+`, `CmpNat`), 12 unboxed sum, 13 abstract |
| 2, 3 | telescope, count: visible parameters, then kind variables |
| 4 | number of visible parameters |
| 5 | result kind |
| 6, 7 | constructors: list of Refs, count. For a class, its dictionary constructor. |
| 8 | synonym: its right side. Newtype: its field's type. In terms of the telescope. |
| 9 | flags: 1 declared with GADT syntax, 2 every constructor is nullary, 4 values are unlifted, 8 is a constraint, 16 instance of a data family is a newtype, 32 declared injective |
| 10 | rep code of a saturated value: 0 for lifted types |
| 11 | index in CLASSES |
| 12 | associated class Ref, or for flavour 9 the family's Ref |
| 13, 14 | flavour 9: the family arguments it instantiates, a list of types over its telescope, count. Family with injectivity: list of 0/1 per parameter, count. |
| 15 | first equation in FAM_INSTS of a closed family; they are consecutive, ending where the family changes |

**DATACONS**

| Word | Meaning |
|---|---|
| 0 | its Ref |
| 1 | its type constructor |
| 2 | 1-based tag |
| 3, 4, 5 | telescope: universal variables (the type's own parameters, all of them, in the same order as its telescope), then existentials; count of universals; count of existentials |
| 6, 7 | GADT equalities: list of pairs (universal's index, type), count of pairs |
| 8, 9 | other context: list of predicate types, count |
| 10, 11 | field types, count |
| 12 | field labels: list of selector Refs, one per field, or 0 when it isn't a record |
| 13 | strictness: list, one per field: 0 lazy, 1 strict; then one more per field for what the source says: `3 * u + s`, plus 16 if GHC unpacks it, where u is 1 for `NOUNPACK`, 2 for `UNPACK` and s is 1 for `~`, 2 for `!`. A home module's file has 0 instead of the list when all are 0. |
| 14, 15 | rep codes of what the heap object holds, count: context dictionaries, then fields, unpacked. Zero-width ones are listed; GADT equalities are not. |
| 16 | how to rebuild each source field from those, below; 0 when each is stored as it is |
| 17, 18 | the type as the user sees it: telescope, count. Specified variables are in the user's order. |
| 19 | the rest of that type |

The flags of a constructor are in its ENTS record: 1 has a wrapper function `$WC`, 2 declared
infix, 4 newtype constructor, 8 belongs to a class dictionary. The wrapper takes the arguments of the
type in words 17 to 19, a dictionary for each predicate and then the fields as the user sees them; it
evaluates strict fields and unpacks. A constructor without one can be called as `C` with the
same arguments, or allocated directly.

Word 16 is a list with one entry per field, in order:

- `0` takes the next stored value;
- `1, con Ref` applies the constructor to the entries that follow, one per field of that constructor;
- `2, n` makes an unboxed tuple of the n entries that follow;
- `3` stands for a field unpacked from a type with several constructors, which fhc can't rebuild:
  one constructor in the 156 packages checked.

In the object, pointers come first and then everything else, each group in the order of word 14.
Values smaller than a word are aligned to their own size, so two `Word32`s share a word. A
constructor without fields has one unused word.

**CLASSES**

| Word | Meaning |
|---|---|
| 0 | its Ref |
| 1, 2 | superclasses: list of predicate types over the class's telescope, count |
| 3, 4 | methods: 3 words each: Ref; default: 0 none, 1 same type, 2 `default` signature; the default's Ref (`$dm..`), whose IDS type starts with the class like the method's; count |
| 5, 6 | functional dependencies: per dependency: n, n parameter indexes, m, m parameter indexes; count |
| 7, 8 | associated types: per type: Ref, its default as an index in FAM_INSTS or 0; count |
| 9 | the dictionary's data constructor Ref |
| 10, 11 | minimal definition in prefix form, words: 0 = no condition; else 1 = method Ref follows, 2 = all of the next n, n follows, 3 = any of the next n, n follows |
| 12 | flags: 1 the dictionary is the single method or superclass itself (a newtype) |

A method's type in IDS includes the class: `forall a. Show a => a -> String`.
A dictionary object holds the superclasses, then the methods, in these orders.

**INSTS**

| Word | Meaning |
|---|---|
| 0 | class Ref |
| 1 | dictionary function Ref; its IDS type gives the context |
| 2, 3 | telescope, count |
| 4, 5 | head: list of visible argument types with synonyms expanded, count |
| 6, 7 | context: list of predicate types, count |
| 8 | 0 plain, 1 OVERLAPPABLE, 2 OVERLAPPING, 3 OVERLAPS, 4 INCOHERENT; plus 16 when it is an orphan |
| 9 | defining module |
| 10, 11 | kinds of the invisible arguments, as in FAM_INSTS |

**FAM_INSTS**: one per equation, for open, closed and data families.

| Word | Meaning |
|---|---|
| 0 | family Ref |
| 1, 2 | telescope, count |
| 3, 4 | left side: list of visible argument types with synonyms expanded, count |
| 5 | right side. For a data instance, a Con of its representation type (flavour 9). |
| 6, 7 | kinds of the invisible arguments, list of types and count, only when the equation constrains one (`Compare (a :: Natural) b`); else 0 |
| 8 | flags: 1 orphan, 2 data instance, 4 not an equation but an associated type's default, whose left side is the family's own parameters |
| 9 | defining module |
| 10 | earlier equations of a closed family that this one is not compatible with: list, preceded by its count, of positions counted from the family's first equation; 0 when there are none |

**PATSYNS**

| Word | Meaning |
|---|---|
| 0 | its Ref |
| 1, 2, 3 | telescope: universals, then existentials; counts |
| 4, 5 | required context, count |
| 6, 7 | provided context, count |
| 8, 9 | argument types, count |
| 10 | result type |
| 11 | field labels as in DATACONS, or 0 |
| 12 | matcher Ref (`$mP`) |
| 13 | builder Ref (`$bP`), or 0 |
| 14 | flags: 1 the matcher's continuation takes a void argument, 2 the builder takes a void argument, 4 declared infix |

## Finding instances

HEADS files the instances of a class, and the equations of an open or data family, by what one of
their arguments starts with. That argument's position is chosen per class, where the fewest
instances have a variable. A key is

- the Ref of a type constructor, `0x4000_0002` for `a -> b`, or a hash of a literal with bits
  31..30 = 01 and bit 0 set;
- 0 for the instances with a variable there;
- `0xFFFF_FFFF`, whose "first entry" is the chosen position, or `0xFFFF_FFFE`, all of them.

`World.candidates` and `World.next` combine this with the instances of home modules.

## Which entities are included

Everything a program can name or needs implicitly: whatever any module exports, with parents,
constructors, fields and methods; dictionary functions; default methods; matchers and builders;
dictionary constructors; the primitive types and operations of `GHC.Prim`, including pseudo-ops
such as `seq` and `coerce`; boxed tuples and constraint tuples to 64; unboxed tuples to 64 and
unboxed sums to 8. Other top-level names in an interface are left out, except in modules that use
Template Haskell: the results of their splices can mention any name of theirs.

For a project of 156 packages and 2,832 modules that is 124,000 entities and 32,000 instances in
30 MB. The export takes 1.6 seconds and 1.8 GB of memory, and the lookup tables 0.03 seconds.
