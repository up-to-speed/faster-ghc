#!/bin/sh
# discover.sh NAME INPUT OUTPUT: writes a main module that runs all modules called *Case, as hspec-discover does for *Spec.
cases=$(cd "$(dirname "$1")" && ls *Case.hs | sed 's/\.hs$//')
{
    echo "{-# LINE 1 \"$1\" #-}"
    echo "module Main (main) where"
    for c in $cases; do echo "import $c qualified"; done
    echo "main :: IO ()"
    echo "main = sequence_ ["
    for c in $cases; do echo "    $c.run,"; done
    echo "    pure ()]"
} >"$3"
