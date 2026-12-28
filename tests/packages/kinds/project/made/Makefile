all:
	mkdir -p built
	ghc -v0 -package-env - -this-unit-id made-1.0 -isrc -outputdir built src/Made.hs
copy install register unregister haddock doc check clean:
	@echo "make $@"
