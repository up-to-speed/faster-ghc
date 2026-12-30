# Makes the package `pack` in the folder `pack` and the database `packages`, as a build does that then compiles a program with it.
set -e
ghc=$GHC_ROOT/bin/ghc
unit=pack-0-inplace
case $(uname) in Darwin) library=libHS$unit-ghc9.8.4.dylib ;; *) library=libHS$unit-ghc9.8.4.so ;; esac
$ghc -v0 -O0 -ipack -this-unit-id $unit -dynamic -fforce-recomp -osuf dyn_o -hisuf dyn_hi -c pack/Pack.hs
$ghc -v0 -O0 -ipack -this-unit-id $unit -fforce-recomp -c pack/Pack.hs
# In a word of its own, `@rpath/..` would be a file with more options for GHC.
$ghc -v0 -shared -dynamic -no-auto-link-packages -package base -package template-haskell -dylib-install-name@rpath/$library pack/Pack.dyn_o -o pack/$library
rm -f pack/libHS$unit.a && ZERO_AR_DATE=1 ar -qcs pack/libHS$unit.a pack/Pack.o
[ -d packages ] || $GHC_ROOT/bin/ghc-pkg init packages
id() { $GHC_ROOT/bin/ghc-pkg field "$1" id --simple-output; }
cat > pack.conf <<END
name: pack
version: 0
id: $unit
key: $unit
exposed: True
exposed-modules: Pack
abi: $($ghc --abi-hash -ipack -this-unit-id $unit Pack)
import-dirs: \${pkgroot}/pack
library-dirs: \${pkgroot}/pack
dynamic-library-dirs: \${pkgroot}/pack
hs-libraries: HS$unit
depends: $(id base) $(id template-haskell)
END
$GHC_ROOT/bin/ghc-pkg -v0 --package-db packages update --force pack.conf
rm pack.conf
