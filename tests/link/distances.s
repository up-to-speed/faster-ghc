; A table of distances between instructions, like those of GHC's jumps: 8 bytes each, aligned to 4. It is longer than the stretches in
; which the linker fills a file, so some of them lie across an end.
.text
.p2align 3
    nop
.globl _table
_table:
.set Ln, 0
.rept 40000
    .quad _here - _table + Ln
    .set Ln, Ln + 1
.endr
.globl _here
.p2align 2
_here:
    ret
.subsections_via_symbols
