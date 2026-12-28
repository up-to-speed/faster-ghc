#!/usr/bin/env python3
"""used.py FOLDER: counts how many packages use each option of GHC. FOLDER has the packages as Hackage gives them (NAME-VERSION.tar.gz, at any depth).

One line for each option: the packages whose library has it in its .cabal file, those in which any component has it, and those with a module that asks for it
in an OPTIONS_GHC pragma. Values are cut off (`-with-rtsopts=..`), as are the numbers at the end of an option."""
import collections, os, re, sys, tarfile

FIELD = re.compile(r'^([ \t]*)(ghc-options|ghc-shared-options|ghc-prof-options)[ \t]*:(.*)$', re.I)
STANZA = re.compile(r'^(library|foreign-library|executable|test-suite|benchmark|common|flag|source-repository|custom-setup)\b', re.I)
WORD = re.compile(r'"(?:[^"\\]|\\.)*"|[^\s,]+')
PRAGMA = re.compile(r'\{-#\s*OPTIONS(?:_GHC)?\s+(.*?)#-\}', re.S | re.I)


def width(line): return len(line.expandtabs()) - len(line.expandtabs().lstrip())


def short(word):
    word = word.strip('"')
    word = re.sub(r'(?<=[a-z])=.*', '=..', word)
    word = re.sub(r'^(-with-rtsopts|-opt[a-zA-Z]+?|-pgm[a-zA-Z])(?=[-A-Z/]).*', r'\1..', word) if not word.startswith('-optimi') else word
    return re.sub(r'(?<=[a-z])\d+$', '', word) if not re.match(r'-[OgWj]', word) else word


def of_cabal(text):
    """(option, whether a library has it) for each word of the option fields"""
    lines = text.replace('\r', '').split('\n'); i = 0; stanza = 'library'
    while i < len(lines):
        s = STANZA.match(lines[i])
        if s: stanza = s[1].lower()
        m = FIELD.match(lines[i]); i += 1
        if not m: continue
        value = [m[3]]
        while i < len(lines) and (not lines[i].strip() or width(lines[i]) > width(m[1] + 'x')):
            if not lines[i].strip().startswith('--'): value.append(lines[i])
            i += 1
        for w in WORD.findall(' '.join(value)):
            if w.strip('"').startswith('-'): yield short(w), stanza in ('library', 'common')


def main():
    library, cabal, pragma, packages = (collections.defaultdict(set) for _ in range(4))
    for top, _, names in os.walk(sys.argv[1]):
        for name in names:
            if not name.endswith('.tar.gz') or name.startswith('0'): continue
            package = name[:-7]
            try:
                with tarfile.open(top + '/' + name) as t:
                    for f in t:
                        if not f.isfile() or not f.name.endswith(('.cabal', '.hs', '.lhs', '.hsc', '.x', '.y', '.chs')): continue
                        text = t.extractfile(f).read().decode('utf-8', 'replace')
                        if f.name.endswith('.cabal'):
                            if f.name.count('/') != 1: continue
                            packages[''].add(package)
                            for w, own in of_cabal(text):
                                cabal[w].add(package)
                                if own: library[w].add(package)
                        elif 'OPTIONS' in text:
                            for m in PRAGMA.findall(text):
                                for w in m.replace(',', ' ').split():
                                    if w.startswith('-'): pragma[short(w)].add(package)
            except (OSError, EOFError, tarfile.TarError) as e: print(name, e, file=sys.stderr)
    print('# %d packages. Those whose library has the option in its .cabal file, those in which any component has it, those with a module that asks for it' % len(packages['']))
    for w in sorted(set(cabal) | set(pragma), key=lambda w: (-len(cabal[w] | pragma[w]), w)):
        print('%5d %5d %5d  %s' % (len(library[w]), len(cabal[w]), len(pragma[w]), w))


if __name__ == '__main__': main()
