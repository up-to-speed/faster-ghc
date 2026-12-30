"""The modules that `run.py` compiles, made from the lines that `List.hs` prints about GHC's libraries.

`KINDS` has a function for each kind of module. It gives pairs: what the module is about, and its text, in which `THIS` stands for its name. Every import is qualified and names its
package, so a module can be about anything that a library exports."""
import re

EVERYTHING = '{-# LANGUAGE MagicHash, GADTs, PackageImports, UnboxedTuples, DataKinds, PolyKinds, TypeOperators, RankNTypes, NoMonomorphismRestriction #-}'
TYPE_OR_CON = re.compile(r"[A-Z][\w']*#*|:[!#$%&*+./<=>?@\\^|~:-]+")
NAME = re.compile(r"[a-zA-Z_][\w']*#*")
# GHC has code for operations on vectors only with LLVM.
VECTOR = re.compile(r'X(2|4|8|16|32|64)(?!\d)')


class Library:
    """The lines of the list, by their first word. Of a thing that several modules export only the first line is kept."""
    def __init__(self, text):
        self.lines, seen = {}, set()
        for l in text.splitlines():
            what, *parts = l.split('\t')
            if what in ('type', 'class', 'data', 'record'):
                if (what, parts[3], parts[2]) in seen: continue
                seen.add((what, parts[3], parts[2]))
            self.lines.setdefault(what, []).append(parts)

    def hidden(self): return [name for name, visible in self.lines['package'] if visible == 'no']

    def data(self, what='data'):
        """The types whose constructors can be named: package, module, name, where it is defined, number of parameters, constructors as (name, number of fields, the rest)."""
        for package, module, name, home, n, *cons in self.lines[what]:
            cons = [(c[0], int(c[1]), c[2:]) for c in (c.split(' ') for c in cons)]
            if all(TYPE_OR_CON.fullmatch(x) for x in [name] + [c[0] for c in cons]): yield package, module, name, home, int(n), cons


def of(alias, name): return f'({alias}.{name})' if not NAME.fullmatch(name) else f'{alias}.{name}'


def applied(alias, name, n): return ' '.join([of(alias, name)] + [f'a{i}' for i in range(n)])


def pattern(alias, con, inner='', at=-1):
    name, n, _ = con
    fields = [inner if i == at else '_' for i in range(n)]
    return '(' + ' '.join([of(alias, name)] + fields) + ')' if fields else of(alias, name)


def module(*lines, imports, language=EVERYTHING): return '\n'.join([language, 'module THIS where', *imports, '', *lines]) + '\n'


def matches(l):
    """Functions that match the constructors of a data type: all, every second one, below other types, and one inside another. They bring warnings about what is missing or redundant."""
    types = {(home, name): (package, module_, cons) for package, module_, name, home, _, cons in l.data()}
    for package, module_, name, home, n, cons in l.data():
        aliases = {(package, module_): 'Q'}
        ty, first, last = applied('Q', name, n), pattern('Q', cons[0]), pattern('Q', cons[-1])
        b = [f'every :: {ty} -> Int'] + [f'every {pattern("Q", c)} = {i}' for i, c in enumerate(cons)] + ['']
        if len(cons) > 1: b += [f'gaps :: {ty} -> Int'] + [f'gaps {pattern("Q", c)} = {i}' for i, c in enumerate(cons) if i % 2 == 0] + ['']
        b += [f'below :: Maybe ({ty}) -> {ty} -> Int', f'below (Just {first}) _ = 1', f'below Nothing {last} = 2', f'below _ {first} = 3', '']
        b += [f'pairs :: [{ty}] -> Either ({ty}) Bool -> Int', f'pairs [_, {last}] (Right True) = 1', f'pairs ({first} : _) (Left {first}) = 2', 'pairs (_ : _ : _) (Right False) = 3', '']
        nested = []
        for c in cons:
            for at, field in enumerate(c[2]):
                inner = types.get(tuple(field.rpartition('.')[::2]))
                if not inner: continue
                alias = aliases.setdefault(inner[:2], f'R{len(aliases)}')
                for d in dict.fromkeys(d[0] for d in (inner[2][0], inner[2][-1])):
                    con = next(x for x in inner[2] if x[0] == d)
                    nested.append(f'nested {pattern("Q", c, pattern(alias, con), at)} = {len(nested)}')
                break
        if nested: b += [f'nested :: {ty} -> Int'] + nested[:40]
        yield f'{home}.{name}', module(*b, imports=['import Prelude (Int, Maybe (..), Bool (..), Either (..))'] + [f'import qualified "{p}" {m} as {a}' for (p, m), a in aliases.items()])


def records(l):
    """Values of a record with some fields missing, updates, and matches by field."""
    for package, module_, name, home, n, cons in l.data('record'):
        ty, b = applied('Q', name, n), []
        if not all(NAME.fullmatch(f) for c in cons for f in c[2]): continue
        for i, (con, _, fields) in enumerate([c for c in cons if c[2]][:6]):
            give = lambda some: ', '.join(f'Q.{f} = undefined' for f in some)
            b += [f'make{i} = Q.{con} {{ {give(fields[::2])} }}', '', f'whole{i} = Q.{con} {{ {give(fields)} }}', '']
            b += [f'change{i} :: {ty} -> {ty}', f'change{i} r = r {{ {give(fields[:3])} }}', '', f'same{i} r = r {{ Q.{fields[-1]} = Q.{fields[-1]} r }}', '']
            b += [f'first{i} Q.{con} {{ ' + ', '.join(dict.fromkeys([f'Q.{fields[0]} = x'] + [f'Q.{f} = _y' for f in fields[-1:] if f != fields[0]])) + ' } = x', '']
            b += [f'some{i} (Q.{con} {{}}) = 1 :: Int', f'some{i} _ = 2', '']
        yield f'{home}.{name}', module(*b, imports=[f'import qualified "{package}" {module_} as Q'])


ALL_VALUES = EVERYTHING.replace(' #-}', ', FlexibleContexts, ImpredicativeTypes #-}')


def in_parts(l, size=40):
    """The values of each library module, those that an earlier one exports left out: package, module, the number of the first one, and at most `size` pairs of a name and how many arguments it takes."""
    seen = set()
    for package, module_, *names in l.lines['values']:
        new = []
        for name, home, n in zip(names[::3], names[1::3], names[2::3]):
            if (home, name) in seen or name[0] in '$([' or name == ':' or VECTOR.search(name): continue
            seen.add((home, name))
            new.append((name, int(n)))
        for i in range(0, len(new), size): yield package, module_, i, new[i:i + size]


def values(l):
    """All values bound once more without a signature. GHC finds out their types, warns about the missing signatures, and gives each a closure."""
    for package, module_, i, names in in_parts(l):
        b = [f'v{j} = {of("Q", n)}' for j, (n, _) in enumerate(names, i)]
        yield f'{module_}, from {names[0][0]} on', module(*b, imports=['import Prelude ()', f'import qualified "{package}" {module_} as Q'], language=ALL_VALUES)


def calls(l):
    """All functions called with all their arguments. With `-O` this reads their unfoldings."""
    for package, module_, i, names in in_parts(l):
        b = [f'c{j} {xs} = {of("Q", f)} {xs}' for j, (f, n) in enumerate(names, i) if n for xs in [' '.join(f'x{k}' for k in range(n))]]
        if b: yield f'{module_}, from {names[0][0]} on', module(*b, imports=['import Prelude ()', f'import qualified "{package}" {module_} as Q'], language=ALL_VALUES)


# Types to make an instance for, by the kind of a class's parameter
INSTANCES = {'D': ('*', 'k', 'k1', 'k2'), 'F': ('* -> *', 'k -> *', 'k1 -> *'), 'G': ('* -> * -> *', 'k -> k1 -> *', 'k1 -> k2 -> *', 'k -> k -> *'),
             'H': ('(* -> *) -> * -> *', '(k -> *) -> k -> *', '(k1 -> *) -> k2 -> *')}
OWN_TYPES = '''data D = D | E Int deriving (Eq, Ord, Show, Read)
data F a = F a | L deriving (Eq, Ord, Show, Functor, Foldable, Traversable)
instance Applicative F where { pure = F; F f <*> F a = F (f a); _ <*> _ = L }
instance Monad F where { F a >>= f = f a; L >>= _ = L }
data G a b = G a b | N deriving (Eq, Ord, Show, Functor)
newtype H f a = H (f a)
'''


def classes(l):
    """An instance without methods for each class, and the class in a synonym for constraints."""
    language = '{-# LANGUAGE ConstraintKinds, MultiParamTypeClasses, FlexibleInstances, FlexibleContexts, UndecidableInstances, PackageImports, DataKinds, PolyKinds, AllowAmbiguousTypes, DeriveTraversable #-}'
    for package, module_, name, home, *kinds in l.lines['class']:
        plain = [re.sub(r'\bk\d?_\w+', 'k', k.replace('GHC.Types.', '').replace('Type', '*')) for k in kinds]
        types = [next((t for t, fitting in INSTANCES.items() if k in fitting), None) for k in plain]
        if None in types or not TYPE_OR_CON.fullmatch(name): continue
        head, vs = of('Q', name), ' '.join(f'a{i}' for i in range(len(types)))
        yield f'{home}.{name}', module(OWN_TYPES, ' '.join([f'instance {head}'] + types), '', f'type Both {vs} = ({head} {vs}, Show Int)', imports=[f'import qualified "{package}" {module_} as Q'], language=language)


def instances(l, size=20):
    """Every instance asked for at its own type, given what its context wants."""
    language = EVERYTHING.replace(' #-}', ', ConstraintKinds, QuantifiedConstraints, FlexibleContexts, AllowAmbiguousTypes, UndecidableInstances #-}')
    every = sorted(l.lines['instance'])
    for i in range(0, len(every), size):
        b = ['data Has c where { Has :: c => Has c }', '']
        for j, (_, variables, context, head) in enumerate(every[i:i + size], i):
            b += [f'i{j} :: ' + (f'forall {variables}. ' if variables else '') + (f'{context} => ' if context != '()' else '') + f'Has ({head})', f'i{j} = Has', '']
        yield f'{every[i][3]} and more', module(*b, imports=['import Prelude ()'] + [f'import qualified {m}' for m in dict.fromkeys(m for x in every[i:i + size] for m in x[0].split(','))], language=language)


def exports(l):
    """Each library module exported once more as a whole."""
    for package, module_ in l.lines['module']:
        yield module_, f'{{-# LANGUAGE PackageImports, MagicHash #-}}\nmodule THIS (module {module_}, THIS.own) where\nimport "{package}" {module_}\nimport qualified Prelude\nown :: Prelude.Int -> Prelude.String\nown n = Prelude.show (n Prelude.+ 1)\n'


CHECKSUM = 'litE (integerL (foldl (\\h c -> (h * 33 + toInteger (fromEnum c)) `mod` 1000000007) 7 (show i)))'
SPLICES = EVERYTHING.replace(' #-}', ', TemplateHaskell, ExplicitNamespaces #-}')


def reify(l):
    """What a splice hears about each type, class and family. The module keeps a checksum of the answer."""
    for package, module_, name, home in l.lines['type']:
        if name[0] == '(' or name.startswith('$'): continue
        b = ['asked :: Int -> Int', f"asked n = n + $(do {{ i <- reify ''{of('Q', name)}; {CHECKSUM} }})", '', 'later :: Int -> [Int]', 'later k = [k + asked i | i <- [1 .. k]]']
        yield f'{home}.{name}', module(*b, imports=['import Language.Haskell.TH', f'import qualified "{package}" {module_} as Q'], language=SPLICES)


def reify_values(l):
    """The same for all values, constructors and pattern synonyms, 40 in a module."""
    for package, module_, i, names in in_parts(l):
        b = [f"v{j} = $(do {{ i <- reify '{of('Q', n)}; {CHECKSUM} }}) :: Integer" for j, (n, _) in enumerate(names, i)]
        yield f'{module_}, from {names[0][0]} on', module(*b, imports=['import Language.Haskell.TH', f'import qualified "{package}" {module_} as Q'], language=SPLICES)


# For each module types of it, applied so that they have values
CONTAINED = {
    'Data.Map': ['(X.Map Int Bool)', '(X.Map String (X.Map Int Char))'], 'Data.Set': ['(X.Set Int)'], 'Data.IntMap': ['(X.IntMap String)'], 'Data.IntSet': ['X.IntSet'], 'Data.Sequence': ['(X.Seq Int)', '(X.ViewL Int)'],
    'Data.Tree': ['(X.Tree Int)'], 'Data.Text': ['X.Text'], 'Data.Text.Lazy': ['X.Text'], 'Data.ByteString': ['X.ByteString'], 'Data.ByteString.Lazy': ['X.ByteString'], 'Data.ByteString.Short': ['X.ShortByteString'],
    'Data.Array': ['(X.Array Int Char)'], 'Data.List.NonEmpty': ['(X.NonEmpty Int)'], 'Data.Ratio': ['(X.Ratio Int)'], 'Data.Complex': ['(X.Complex Double)'], 'Data.Version': ['X.Version'], 'Data.Void': ['X.Void'],
    'Data.Proxy': ['(X.Proxy Int)', '(X.Proxy Maybe)'], 'Data.Functor.Identity': ['(X.Identity Int)'], 'Data.Functor.Const': ['(X.Const Int Char)'], 'Data.Functor.Compose': ['(X.Compose Maybe [] Int)'],
    'Data.Functor.Product': ['(X.Product Maybe [] Int)'], 'Data.Functor.Sum': ['(X.Sum Maybe [] Int)'],
    'Data.Monoid': ['(X.Sum Int)', '(X.Product Int)', 'X.Any', 'X.All', '(X.First Int)', '(X.Last Int)', '(X.Dual String)', '(X.Alt Maybe Int)', '(X.Ap Maybe String)', '(X.Endo Int)'],
    'Data.Semigroup': ['(X.Max Int)', '(X.Min Int)', '(X.WrappedMonoid String)', '(X.Arg Int Char)'], 'Data.Ord': ['(X.Down Int)'], 'Data.Word': ['X.Word8', 'X.Word64'], 'Data.Int': ['X.Int16'], 'Numeric.Natural': ['X.Natural'],
    'Data.Char': ['X.GeneralCategory'], 'Data.Fixed': ['X.Centi', '(X.Fixed X.E6)'], 'Data.Unique': ['X.Unique'], 'Data.IORef': ['(X.IORef Int)'], 'Control.Applicative': ['(X.ZipList Int)'],
    'GHC.Generics': ['(X.Par1 Int)', '(X.K1 X.R Int Char)', 'X.Fixity', '(X.U1 Int)', '((X.:*:) Maybe [] Int)'], 'Data.Type.Equality': ['(Int X.:~: Int)'], 'Data.Typeable': ['X.TypeRep'], 'Data.Dynamic': ['X.Dynamic'],
    'Foreign': ['(X.Ptr Int)'], 'System.IO': ['X.IOMode', 'X.Handle', 'X.BufferMode'], 'System.Exit': ['X.ExitCode'], 'Control.Exception': ['X.SomeException', 'X.ArithException', 'X.IOException'],
    'Data.Time.Clock': ['X.UTCTime', 'X.NominalDiffTime'], 'Data.Time.Calendar': ['X.Day'], 'Data.Time.LocalTime': ['X.TimeZone', 'X.LocalTime'], 'Language.Haskell.TH': ['X.Name', 'X.Dec', 'X.Type', 'X.Exp'],
    'System.Process': ['X.CmdSpec'], 'System.Directory': ['X.Permissions'], 'Text.Read.Lex': ['X.Lexeme'], 'GHC.Stack': ['X.SrcLoc', 'X.CallStack'], 'GHC.TypeLits': ['X.SomeNat', 'X.SomeSymbol'],
}
DERIVING = ('{-# LANGUAGE Haskell2010, DerivingStrategies, DerivingVia, DeriveAnyClass, DeriveGeneric, DeriveDataTypeable, DeriveTraversable, DeriveLift, StandaloneDeriving, '
            'GeneralizedNewtypeDeriving, UndecidableInstances, FlexibleContexts, FlexibleInstances, TypeOperators, DataKinds, MultiParamTypeClasses, TypeFamilies #-}')
DERIVABLE = ['Control.DeepSeq (NFData)', 'Data.Binary (Binary)', 'Data.Data (Data)', 'Data.Ix (Ix)', 'Data.Monoid (Any (..))', 'Foreign.Storable (Storable)', 'GHC.Generics (Generic, Generic1)', 'Language.Haskell.TH.Syntax (Lift)']


def deriving(_):
    """Types with a field of a library type that derive groups of classes in all ways. Many of these the type has no instance for, and then both must say so in the same words."""
    for library, types in CONTAINED.items():
        for t in types:
            two = f'data P a = P a {t} | Q {{ field :: {t}, other :: [a] }}'
            three, new = f'{two} | {t} :*& Maybe a', f'newtype N = N {{ unN :: {t} }}'
            for what, *b in [
                ('functors', f'{three} deriving stock (Generic, Generic1, Functor, Foldable, Traversable)', f'{new} deriving stock Generic'),
                ('Show, Eq', f'{three} deriving stock (Show, Eq)', f'{new} deriving newtype (Show, Eq)'),
                ('Ord', f'{three} deriving stock (Eq, Ord)', f'{new} deriving newtype (Eq, Ord)', 'f :: N -> N -> Bool', 'f a b = a <= b || unN a > unN b'),
                ('Read, Data', f'{two} deriving stock (Read, Data)'),
                ('classes with defaults', f'{two} deriving stock (Generic, Lift) deriving anyclass (NFData, Binary)'),
                ('Monoid', f'{new} deriving newtype (Semigroup, Monoid, NFData)', 'g :: [N] -> N', 'g = mconcat'),
                ('Num', f'{new} deriving newtype (Eq, Ord, Num, Enum, Real, Integral)', 'g :: N -> N', 'g x = x + 1'),
                ('via another type', f'data E = E {t} {t} deriving stock (Eq, Ord, Bounded, Ix)', f'newtype V = V {t} deriving (Semigroup, Monoid) via Any'),
            ]: yield f'{t.replace("X.", library + ".")}: {what}', module(*b, imports=[f'import {d}' for d in DERIVABLE] + [f'import qualified {library} as X'], language=DERIVING)


KINDS = {'matches': matches, 'records': records, 'values': values, 'calls': calls, 'classes': classes, 'instances': instances, 'exports': exports, 'deriving': deriving, 'reify': reify, 'reify-values': reify_values}
# What GHC doesn't accept in these is left out: a line, or a paragraph.
TRIMMED = ('records', 'values', 'calls', 'instances', 'reify-values')
