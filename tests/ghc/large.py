#!/usr/bin/env python3
"""Compiles modules that have one very large declaration each, with GHC and with our ghc command, and compares the files.

large.py [-n FACTOR] [NAME..]    FACTOR makes the declarations smaller or larger; with 1 they have a few hundred to a few thousand parts

OURS=PROGRAM    our ghc command, `out/ghc` if nothing is said
GHC=PROGRAM     the real GHC 9.8.4, the first `ghc` in the search path if nothing is said
"""
import hashlib, os, shutil, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
OURS = os.path.abspath(os.environ.get('OURS', os.path.join(HERE, '../../out/ghc')))
GHC = os.path.realpath(os.environ.get('GHC') or shutil.which('ghc') or sys.exit('large.py: there is no ghc in the search path'))
MOST = 170  # seconds for each compiler
args = sys.argv[1:]
f = 1.0
if args[:1] == ['-n']: f, args = float(args[1]), args[2:]

def n(x): return max(2, int(x * f))
def lines(k, form, sep='\n'): return sep.join(form % ((i,) * form.count('%d')) for i in range(k))
KINDS = {
 'Lenses': lambda: 'data Big = Big\n  { ' + lines(n(300), '_a%d :: Int', '\n  , ') + '\n  }\n\n' + lines(n(300), 'a%d :: Functor f => (Int -> f Int) -> Big -> f Big\na%d f r = fmap (\\y -> r { _a%d = y }) (f (_a%d r))\n'),
 'Record': lambda: 'data Big = Big\n  { ' + lines(n(400), 'a%d :: Int', '\n  , ') + '\n  } deriving (Eq, Ord, Show, Read)\n\nzero :: Big\nzero = Big { ' + lines(n(400), 'a%d = %d', ', ') + ' }\n',
 'Enum': lambda: 'data E = ' + lines(n(1000), 'C%d', ' | ') + '\n  deriving (Eq, Ord, Enum, Bounded, Show, Read)\n',
 'Sum': lambda: 'data S = ' + lines(n(300), 'S%d Int [S]', ' | ') + '\n  deriving (Eq, Ord, Show)\n\nsize :: S -> Int\n' + lines(n(300), 'size (S%d n xs) = n + %d + sum (map size xs)') + '\n',
 'Case': lambda: 'f :: Int -> Int\n' + lines(n(1500), 'f %d = %d * 3') + '\nf n = n\n',
 'Strings': lambda: 'g :: String -> Int\n' + lines(n(400), 'g "word%d" = %d') + '\ng _ = 0\n',
 'List': lambda: 'xs :: [(Int, String)]\nxs =\n  [ ' + lines(n(3000), '(%d, "entry %d")', '\n  , ') + '\n  ]\n',
 'Do': lambda: 'run :: IO ()\nrun = do\n' + lines(n(800), '  x%d <- fmap (+ %d) (pure 1)\n  print x%d') + '\n',
 'Let': lambda: 'h :: Int -> Int\nh x0 =\n  let ' + '\n      '.join('x%d = x%d + %d' % (i + 1, i, i) for i in range(n(800))) + '\n  in x%d\n' % n(800),
 'Chain': lambda: 'c :: Int -> Int\nc x = x ' + ' '.join('+ (x * %d)' % i for i in range(n(1500))) + '\n',
 'Functions': lambda: lines(n(2000), 'p%d :: Int -> Int -> Bool\np%d a b = a > b + %d || a == %d') + '\n',
 'Instances': lambda: 'class K a where { k :: a -> Int; k _ = 0; j :: a -> String; j x = show (k x) }\n' + lines(n(500), 'data T%d = T%d Int\ninstance K T%d where k (T%d x) = x + %d') + '\n',
 'Local': lambda: 'w :: Int -> [Int]\nw n = [' + lines(n(500), 'q%d', ', ') + ']\n  where\n' + lines(n(500), '    q%d = n + %d') + '\n',
 'Overloaded': lambda: 'v :: (Num a, Ord a) => a -> a\nv x = ' + ' '.join('(if x > %d then x + %d else' % (i, i) for i in range(n(300))) + ' x' + ')' * n(300) + '\n',
 'Applicative': lambda: 'data A = A ' + ' '.join(['Int'] * n(60)) + '\nmk :: Applicative f => f Int -> f A\nmk p = A <$> ' + ' <*> '.join(['p'] * n(60)) + '\n',
 'Nested': lambda: 'z :: Maybe Int -> Maybe Int\nz m0 = ' + ''.join('case m%d of { Nothing -> Nothing; Just y%d -> let m%d = Just (y%d + %d) in ' % (i, i, i + 1, i, i) for i in range(n(150))) + 'm%d' % n(150) + ' }' * n(150) + '\n',
 'Tuple': lambda: 't :: Int -> ' + '(Int, ' * n(200) + 'Int' + ')' * n(200) + '\nt x = ' + '(x, ' * n(200) + 'x' + ')' * n(200) + '\n',
 'Comment': lambda: 'o :: Int\no = 1\n' + lines(n(20000), '-- line %d of a long comment') + '\n',
 'Exports': lambda: lines(n(1500), 'e%d :: Int\ne%d = %d') + '\n',
}
place = tempfile.mkdtemp()
env = {**os.environ, 'FHC_GHC': GHC, 'FHC_GHC_ONLY': '1', 'FHC_GHC_WHY': '1', 'FHC_CACHE': os.path.join(place, 'cache')}


def compile(program, name, out):
    """Seconds, exit status, and the lines of its messages that say most"""
    since = time.time()
    try: p = subprocess.run([program, '-c', name + '.hs', '-o', out + '.o', '-ohi', out + '.hi'], cwd=place, env=env, capture_output=True, text=True, timeout=MOST)
    except subprocess.TimeoutExpired: return MOST, -1, [f'more than {MOST} s']
    return time.time() - since, p.returncode, [l for l in p.stderr.splitlines() if l.strip() and not l.startswith(' ')]


def contents(out):
    files = [os.path.join(place, out + e) for e in ('.o', '.hi')]
    return [hashlib.md5(open(p, 'rb').read()).hexdigest() if os.path.exists(p) else '' for p in files]


bad = 0
try:
    for name, text in KINDS.items():
        if args and name not in args: continue
        with open(os.path.join(place, name + '.hs'), 'w') as h: h.write(f'module {name} where\n\n{text()}')
        theirs, ours = compile(GHC, name, 'theirs' + name), compile(OURS, name, 'ours' + name)
        if theirs[1] == ours[1] == 0: word = 'same' if contents('theirs' + name) == contents('ours' + name) else 'DIFFERENT'
        else: word = 'GHC fails' if theirs[1] else 'left to GHC: ' + ' '.join(ours[2])[:200]
        bad += word != 'same'
        print(f'{name:12} GHC {theirs[0]:6.2f} s   ours {ours[0]:6.2f} s   {word}', flush=True)
finally: shutil.rmtree(place, ignore_errors=True)
sys.exit(1 if bad else 0)
