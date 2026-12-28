.section .data
	.balign 8
	.globl A_y_closure
.type A_y_closure, @object
A_y_closure:
	.quad 1
.section .data
	.balign 8
	.globl A_x_closure
.equiv A_x_closure,A_y_closure
.section .data
	.balign 8
	.globl A_w_closure
.equiv A_w_closure,A_z_closure
.section .data
	.balign 8
	.globl A_z_closure
.type A_z_closure, @object
A_z_closure:
	.quad A_w_closure
	.quad A_x_closure
	.quad .Lq_closure
.section .data
	.balign 8
.equiv .Lq_closure,A_z_closure
	.quad .Lq_closure
.section .rodata
	.balign 8
	.quad 5
.section .note.GNU-stack,"",@progbits
.ident "GHC 9.8.4"
