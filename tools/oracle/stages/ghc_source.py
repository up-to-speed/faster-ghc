#!/usr/bin/env python3
"""ghc_source.py TREE OUT [PACKAGE..]: makes GHC's own packages ready for `export.py --args OUT/args`.

TREE is a configured source tree of GHC 9.8.4. The packages are `ghc` (its `compiler` directory) and its libraries, by default all of them.
Copies their sources to OUT/src, writes there what Hadrian would generate, and the arguments for GHC to OUT/args/<package>-<version>.
Takes a minute."""
import glob, os, re, shutil, subprocess, sys

W = open('/tmp/fghc-research-path').read().strip()
G = os.path.dirname(os.path.dirname(os.path.realpath(os.environ.get('GHC') or shutil.which('ghc') or sys.exit('this needs GHC 9.8.4 on PATH'))))
LIB = G + '/lib/ghc-9.8.4/lib'
INCLUDE = LIB + '/aarch64-osx-ghc-9.8.4/%s/include'
RTS = INCLUDE % 'rts-1.0.2'
# These call themselves by a name without a version (`-this-unit-id` in their .cabal files).
WIRED = ('base', 'ghc-prim', 'ghc-bignum', 'template-haskell')
# What Hadrian sets (hadrian/src/Settings/Packages.hs).
FLAGS = {'ghc': '+internal-interpreter,-build-tool-depends,-with-libzstd', 'ghci': '+internal-interpreter', 'ghc-bignum': '+gmp', 'text': '-simdutf',
         'haskeline': '-examples'}
PRIMOPS = {
    'data-decl': 'data-decl', 'tag': 'primop-tag', 'list': 'primop-list', 'has-side-effects': 'has-side-effects',
    'out-of-line': 'out-of-line', 'commutable': 'commutable', 'code-size': 'code-size', 'can-fail': 'can-fail',
    'strictness': 'strictness', 'fixity': 'fixity', 'primop-info': 'primop-primop-info', 'vector-uniques': 'primop-vector-uniques',
    'vector-tys': 'primop-vector-tys', 'vector-tys-exports': 'primop-vector-tys-exports', 'vector-tycons': 'primop-vector-tycons',
    'docs': 'wired-in-docs'}


def call(args, **o):
    r = subprocess.run(args, capture_output=True, **o)
    if r.returncode: sys.exit('%s: exit %d\n%s' % (' '.join(args)[:300], r.returncode, r.stderr.decode(errors='replace')[-2000:]))
    return r.stdout


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f: f.write(data if isinstance(data, bytes) else data.encode())


def registration(conf):
    """The fields of a package's registration, each as a list of words."""
    out = {}
    for m in re.finditer(r'^([\w-]+):((?:.*\n(?:[ \t].*\n)*))', open(conf).read(), re.M): out.setdefault(m[1], m[2].split())
    return out


class Source:
    def __init__(self, tree, out):
        self.tree, self.out = tree, out
        self.installed = [registration(x) for x in sorted(glob.glob(LIB + '/package.conf.d/*.conf'))]
        self.macros = out + '/cabal_macros.h'
        macro = '#define MIN_VERSION_%s(a,b,c) ((a)<%s||(a)==%s&&(b)<%s||(a)==%s&&(b)==%s&&(c)<=%s)\n'
        versions = [(p['name'][0].replace('-', '_'), (p['version'][0].split('.') + ['0', '0'])[:3]) for p in self.installed]
        write(self.macros, ''.join(macro % (n, a, a, b, a, b, c) for n, (a, b, c) in versions))
        self.include = [x for p in self.installed if p['name'] == ['rts'] for x in p['include-dirs'] if x.startswith('/')]
        self.env = dict(os.environ, HOME=out + '/home')
        os.makedirs(out + '/home', exist_ok=True)

    def tool(self, name):
        """One of GHC's generators, built from its source."""
        program, objects = self.out + '/tools/' + name, self.out + '/tools/%s.o' % name
        if not os.path.exists(program):
            os.makedirs(objects, exist_ok=True)
            d = self.tree + '/utils/' + name
            call([G + '/bin/ghc', '--make', '-O0', '-w', '-v0', '-i' + d, '-outputdir', objects, d + '/Main.hs', '-o', program], env=self.env)
        return program

    def primops(self):
        text = call(['/usr/bin/cc', '-E', '-undef', '-traditional', '-P', '-I' + RTS, '-x', 'c',
                     self.tree + '/compiler/GHC/Builtin/primops.txt.pp'])
        return lambda flag: call([self.tool('genprimopcode'), '--' + flag], input=text)

    def generate(self, name, d):
        if name == 'ghc':
            make = self.primops()
            for k, flag in PRIMOPS.items(): write('%s/primop-%s.hs-incl' % (d, k), make(flag))
            constants = d + '/GHC/Platform/Constants.hs'
            call([self.tool('deriveConstants'), '--gen-haskell-type', '-o', constants, '--tmpdir', self.out + '/tools',
                  '--gcc-program', '/usr/bin/cc', '--nm-program', '/usr/bin/nm', '--target-os', 'darwin'])
            write(d + '/GHC/Settings/Config.hs', '\n'.join([
                'module GHC.Settings.Config', '  ( module GHC.Version, cBuildPlatformString, cHostPlatformString, cProjectName, cBooterVersion',
                '  , cStage, cProjectUnitId ) where', 'import GHC.Prelude.Basic', 'import GHC.Version'] + [
                '%s :: String\n%s = "%s"' % (k, k, v) for k, v in (
                    ('cBuildPlatformString', 'aarch64-apple-darwin'), ('cHostPlatformString', 'aarch64-apple-darwin'),
                    ('cProjectName', 'The Glorious Glasgow Haskell Compilation System'), ('cBooterVersion', '9.8.4'), ('cStage', '2'),
                    ('cProjectUnitId', 'ghc-9.8.4-inplace'))]) + '\n')
        elif name == 'ghc-prim':
            write(d + '/GHC/PrimopWrappers.hs', self.primops()('make-haskell-wrappers'))
        elif name == 'ghc-boot':
            write(d + '/GHC/Version.hs', 'module GHC.Version where\nimport Prelude\n' + ''.join('%s :: String\n%s = "%s"\n' % (k, k, v) for k, v in (
                ('cProjectGitCommitId', '0' * 40), ('cProjectVersion', '9.8.4'), ('cProjectVersionInt', '908'), ('cProjectPatchLevel', '4'),
                ('cProjectPatchLevel1', '4'), ('cProjectPatchLevel2', ''))))
            write(d + '/GHC/Platform/Host.hs', 'module GHC.Platform.Host where\nimport GHC.Platform.ArchOS\nhostPlatformArch :: Arch\n'
                  'hostPlatformArch = ArchAArch64\nhostPlatformOS :: OS\nhostPlatformOS = OSDarwin\nhostPlatformArchOS :: ArchOS\n'
                  'hostPlatformArchOS = ArchOS hostPlatformArch hostPlatformOS\n')
        elif name in ('directory', 'process'):
            call(['/bin/sh', './configure'], cwd=d, env=self.env)

    def hsc2hs(self, d, includes):
        for base, _, names in os.walk(d):
            for n in names:
                f = os.path.join(base, n)
                if not n.endswith('.hsc') or '/tests/' in f or os.path.exists(f[:-1]) or os.path.exists(f[:-2]): continue
                r = subprocess.run([G + '/bin/hsc2hs', '--cc=/usr/bin/cc', '--ld=/usr/bin/cc', '--cross-safe',
                                    '--template=' + LIB + '/template-hsc.h', '--cflag=-Daarch64_HOST_ARCH=1', '--cflag=-Ddarwin_HOST_OS=1',
                                    '--cflag=-D__GLASGOW_HASKELL__=908', '--cflag=-include', '--cflag=' + self.macros]
                                   + includes + [f, '-o', f[:-1]], capture_output=True, text=True, env=self.env, cwd=d)
                # Most of those that fail are for other systems.
                if r.returncode: print('hsc2hs: %s: %s' % (os.path.relpath(f, self.out), r.stderr.strip().split('\n')[0]))

    def prepare(self, f):
        """`f` is the package's registration in GHC's installation."""
        name, version, unit = f['name'][0], f['version'][0], f['id'][0]
        found = [self.tree + '/compiler/ghc.cabal'] if name == 'ghc' else (
            glob.glob('%s/libraries/%s/%s.cabal' % (self.tree, name, name)) + glob.glob('%s/libraries/*/%s/%s.cabal' % (self.tree, name, name)))
        if not found: return print('%s: no source' % name)
        d = self.out + '/src/' + name
        shutil.rmtree(d, ignore_errors=True)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        call(['cp', '-cR', os.path.dirname(found[0]), d])
        self.generate(name, d)
        cabal = d + '/' + name + '.cabal'
        includes = ['-I' + x for x in [d, d + '/include'] + self.include if os.path.isdir(x)]
        if name == 'ghc': includes.append('-I' + self.tree + '/libraries/containers/containers/include')
        for x in sorted(os.listdir(LIB + '/aarch64-osx-ghc-9.8.4')):
            if os.path.isdir(INCLUDE % x): includes.append('-I' + INCLUDE % x)
        self.hsc2hs(d, includes)
        # Which modules are really there, the installation tells.
        order = [sys.executable, '-I', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'order.py')]
        flags, *files = call(order + (['--flags', FLAGS[name]] if name in FLAGS else []) + [cabal]).decode().split('\n')
        listed = ' '.join(f.get('exposed-modules', []) + f.get('hidden-modules', []))
        wanted = re.sub(r'\S+ from \S+', '', listed).replace(',', ' ').split()
        files = [x for x in files if x and any(x.endswith('/' + m.replace('.', '/') + '.hs') for m in wanted)]
        args = ['-hide-all-packages'] + [y for x in f.get('depends', []) for y in ('-package-id', x)]
        args += ['-this-unit-id', name if name in WIRED else unit, '-optP-include', '-optP' + self.macros] + includes
        args += flags.split() + files
        write('%s/args/%s-%s' % (self.out, name, version), '\n'.join(args) + '\n')
        print('%s-%s: %d of %d modules' % (name, version, len(files), len(wanted)), flush=True)


def main():
    if len(sys.argv) < 3 or sys.argv[1].startswith('-'): sys.exit(__doc__)
    s = Source(os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]))
    for f in s.installed:
        if f['name'][0] not in ('rts', 'system-cxx-std-lib') and (len(sys.argv) == 3 or f['name'][0] in sys.argv[3:]): s.prepare(f)


main()
