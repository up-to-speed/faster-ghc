.section .rodata.str,"aMS",@progbits,1
	.balign 8
.Lr1hX_bytes:
	.string "'B"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
.Lr1hT_bytes:
	.string "'A"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
.Lr1hP_bytes:
	.string "T"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
.Lr1hI_bytes:
	.string "A"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
.Lr1hG_bytes:
	.string "main"
.section .data
	.balign 8
.Lu1mD_srt:
	.quad	stg_SRT_2_info
	.quad	ghczmprim_GHCziClasses_zdfEqChar_closure
	.quad	ghczmprim_GHCziClasses_zdfEqList_closure
	.quad	0
.section .text
	.balign 8
	.quad	0
	.long	21
	.long	.Lu1mD_srt-(.Lr1hD_info)+0
.Lr1hD_info:
.Lc1mA:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1mB
.Lc1mC:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x18
	str x18, [ sp, 32 ]
	bl newCAF
	mov x18, x0
	ldp x29, x30, [sp], #16
	cbz x18, .Lc1mz
.Lc1my:
	adrp x17, :got:stg_bh_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_bh_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfEqChar_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfEqChar_closure]
	adrp x22, :got:ghczmprim_GHCziClasses_zdfEqList_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziClasses_zdfEqList_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1mz:
	ldr x18, [ sp, 16 ]
	ldr x18, [ x18 ]
	br x18
.Lc1mB:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Lr1hD_info, .-.Lr1hD_info
.section .data
	.balign 8
.Lr1hD_closure:
	.quad	.Lr1hD_info
	.quad	0
	.quad	0
	.quad	0
.section .data
	.balign 8
.Lu1ow_srt:
	.quad	stg_SRT_2_info
	.quad	base_ControlziExceptionziBase_patError_closure
	.quad	ghczmprim_GHCziClasses_zdfEqInt_closure
	.quad	0
.section .data
	.balign 8
.Lu1ox_srt:
	.quad	stg_SRT_1_info
	.quad	ghczmprim_GHCziClasses_zdfEqDouble_closure
	.quad	0
.section .data
	.balign 8
.Lu1oy_srt:
	.quad	stg_SRT_4_info
	.quad	base_ControlziExceptionziBase_patError_closure
	.quad	ghczmprim_GHCziClasses_zaza_closure
	.quad	.Lr1hD_closure
	.quad	.Lu1ox_srt
	.quad	0
.section .data
	.balign 8
.Lu1oz_srt:
	.quad	stg_SRT_2_info
	.quad	.Lu1ow_srt
	.quad	.Lu1oy_srt
	.quad	0
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1oa_str:
	.string "A.hs:3:65-66|case"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1og_str:
	.string "A.hs:3:65-66|case"
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1ox_srt-(.Ls1kW_info)+0
.Ls1kW_info:
.Lc1nF:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1nG
.Lc1nH:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfEqDouble_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfEqDouble_closure]
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b ghczmprim_GHCziClasses_zeze_info
.Lc1nG:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1kW_info, .-.Ls1kW_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lr1hD_closure-(.Ls1kV_info)+0
.Ls1kV_info:
.Lc1nM:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1nN
.Lc1nO:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x23, .Lr1hD_closure
	add x23, x23, :lo12:.Lr1hD_closure
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b ghczmprim_GHCziClasses_zeze_info
.Lc1nN:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1kV_info, .-.Ls1kV_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	.Lu1oz_srt-(.Lr1hE_info)+0
.Lr1hE_info:
.Lc1nP:
	mov x18, x24
	mov x17, x23
	sub x15, x20, #32
	cmp x15, x28
	b.lo .Lc1nQ
.Lc1nR:
	and x15, x17, #7
	cbz x15, .Lc1n0
.Lc1mZ:
	mov w14, #7
	cmp x15, x14
	b.eq .Lc1mU
.Lc1mT:
	sub x15, x15, #1
.Lu1ot:
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	sub x20, x20, #24
.Lc1mY:
	and x14, x18, #7
	cbz x14, .Lc1ng
.Lc1nf:
	mov w13, #7
	cmp x14, x13
	b.eq .Lc1na
.Lc1n9:
	sub x18, x14, #1
.Lu1ov:
	str x15, [ x20 ]
	sub x20, x20, #8
.Lc1ne:
	cmp x15, x18
	cset x18, ne
	mov w15, #1
	cmp x18, x15
	b.ne .Lc1nV
.Lc1oo:
	adrp x22, :got:ghczmprim_GHCziTypes_False_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziTypes_False_closure]
	add x22, x22, #1
	add x20, x20, #32
	ldr x18, [ x20 ]
	br x18
.Lc1mU:
	mov x15, #65528
	movk x15, #65535, lsl #16
	movk x15, #65535, lsl #32
	movk x15, #65535, lsl #48
	and x15, x17, x15
	ldr x15, [ x15 ]
	ldr w15, [ x15, -4 ]
	ubfm x15, x15, #0, #31
.Lu1os:
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	sub x20, x20, #24
	b .Lc1mY
.Lc1n0:
	adrp x15, .Lc1mW_info
	add x15, x15, :lo12:.Lc1mW_info
	str x15, [ x20, -24 ]
	mov x22, x17
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	sub x20, x20, #24
	and x18, x22, #7
	cbnz x18, .Lc1mW
.Lc1mX:
	ldr x18, [ x22 ]
	br x18
	.quad	2
	.long	30
	.long	.Lu1oz_srt-(.Lc1mW_info)+0
.Lc1mW_info:
.Lc1mW:
	ldr x17, [ x20, 8 ]
	ldr x18, [ x20, 16 ]
	mov x15, x22
	mov x14, #65528
	movk x14, #65535, lsl #16
	movk x14, #65535, lsl #32
	movk x14, #65535, lsl #48
	and x15, x15, x14
	ldr x15, [ x15 ]
	ldr w15, [ x15, -4 ]
	ubfm x15, x15, #0, #31
	b .Lc1mY
.Lc1na:
	mov x14, #65528
	movk x14, #65535, lsl #16
	movk x14, #65535, lsl #32
	movk x14, #65535, lsl #48
	and x18, x18, x14
	ldr x18, [ x18 ]
	ldr w18, [ x18, -4 ]
	ubfm x18, x18, #0, #31
.Lu1ou:
	str x15, [ x20 ]
	sub x20, x20, #8
	b .Lc1ne
.Lc1ng:
	adrp x17, .Lc1nc_info
	add x17, x17, :lo12:.Lc1nc_info
	str x17, [ x20, -8 ]
	mov x22, x18
	str x15, [ x20 ]
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1nc
.Lc1nd:
	ldr x18, [ x22 ]
	br x18
	.quad	67
	.long	30
	.long	.Lu1oz_srt-(.Lc1nc_info)+0
.Lc1nc_info:
.Lc1nc:
	ldr x17, [ x20, 16 ]
	ldr x15, [ x20, 8 ]
	mov x18, x22
	mov x14, #65528
	movk x14, #65535, lsl #16
	movk x14, #65535, lsl #32
	movk x14, #65535, lsl #48
	and x18, x18, x14
	ldr x18, [ x18 ]
	ldr w18, [ x18, -4 ]
	ubfm x18, x18, #0, #31
	b .Lc1ne
.Lc1nV:
	adrp x18, .Lc1np_info
	add x18, x18, :lo12:.Lc1np_info
	str x18, [ x20, 16 ]
	mov x22, x17
	add x20, x20, #16
	and x18, x22, #7
	cbnz x18, .Lc1np
.Lc1nq:
	ldr x18, [ x22 ]
	br x18
	.quad	1
	.long	30
	.long	.Lu1oz_srt-(.Lc1np_info)+0
.Lc1np_info:
.Lc1np:
	ldr x18, [ x20, 8 ]
	mov x17, x22
	and x15, x17, #7
	mov w14, #1
	cmp x15, x14
	b.ne .Lc1oe
.Lc1o0:
	ldr x17, [ x17, 7 ]
	adrp x15, .Lc1nX_info
	add x15, x15, :lo12:.Lc1nX_info
	str x15, [ x20 ]
	mov x22, x18
	str x17, [ x20, 8 ]
	and x18, x22, #7
	cbnz x18, .Lc1nX
.Lc1o1:
	ldr x18, [ x22 ]
	br x18
.Lc1oe:
	ldr x15, [ x17, 6 ]
	ldr x17, [ x17, 14 ]
	adrp x14, .Lc1nv_info
	add x14, x14, :lo12:.Lc1nv_info
	str x14, [ x20, -8 ]
	mov x22, x18
	str x17, [ x20 ]
	str x15, [ x20, 8 ]
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1nv
.Lc1nw:
	ldr x18, [ x22 ]
	br x18
	.quad	2
	.long	30
	.long	.Lu1oy_srt-(.Lc1nv_info)+0
.Lc1nv_info:
.Lc1nv:
	ldr x18, [ x20, 16 ]
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #1
	cmp x14, x13
	b.ne .Lc1ok
.Lc1oj:
	adrp x23, c1og_str
	add x23, x23, :lo12:c1og_str
	add x20, x20, #24
	b base_ControlziExceptionziBase_patError_info
.Lc1nQ:
	mov x24, x18
	mov x23, x17
	adrp x22, .Lr1hE_closure
	add x22, x22, :lo12:.Lr1hE_closure
	ldr x18, [ x19, -8 ]
	br x18
	.quad	1
	.long	30
	.long	.Lu1ow_srt-(.Lc1nX_info)+0
.Lc1nX_info:
.Lc1nX:
	ldr x18, [ x20, 8 ]
	mov x17, x22
	and x15, x17, #7
	mov w14, #1
	cmp x15, x14
	b.ne .Lc1oc
.Lc1o7:
	ldr x17, [ x17, 7 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfEqInt_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfEqInt_closure]
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -8 ]
	str x18, [ x20 ]
	str x17, [ x20, 8 ]
	sub x20, x20, #8
	b ghczmprim_GHCziClasses_zeze_info
.Lc1oc:
	adrp x23, c1oa_str
	add x23, x23, :lo12:c1oa_str
	add x20, x20, #16
	b base_ControlziExceptionziBase_patError_info
.Lc1ok:
	add x21, x21, #64
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi .Lc1on
.Lc1om:
	ldr x14, [ x15, 6 ]
	ldr x15, [ x15, 14 ]
	adrp x13, .Ls1kW_info
	add x13, x13, :lo12:.Ls1kW_info
	str x13, [ x21, -56 ]
	str x17, [ x21, -40 ]
	str x15, [ x21, -32 ]
	sub x17, x21, #56
	adrp x15, .Ls1kV_info
	add x15, x15, :lo12:.Ls1kV_info
	str x15, [ x21, -24 ]
	str x18, [ x21, -8 ]
	str x14, [ x21 ]
	sub x18, x21, #24
	mov x24, x17
	mov x23, x18
	adrp x22, :got:ghczmprim_GHCziClasses_zaza_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziClasses_zaza_closure]
	add x20, x20, #24
	b stg_ap_pp_fast
.Lc1on:
	mov w18, #64
	str x18, [ x19, 904 ]
	mov x22, x15
	b stg_gc_unpt_r1
	.size .Lr1hE_info, .-.Lr1hE_info
.section .data
	.balign 8
.Lr1hE_closure:
	.quad	.Lr1hE_info
	.quad	0
.section .text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	.Lr1hE_closure-(.Lr1hF_info)+0
.Lr1hF_info:
.Lc1pO:
	mov x18, x24
	mov x17, x23
	sub x15, x20, #8
	cmp x15, x28
	b.lo .Lc1pP
.Lc1pQ:
	adrp x15, .Lc1pI_info
	add x15, x15, :lo12:.Lc1pI_info
	str x15, [ x20, -8 ]
	mov x24, x18
	mov x23, x17
	sub x20, x20, #8
	b .Lr1hE_info
	.quad	0
	.long	30
	.long	0
.Lc1pI_info:
.Lc1pI:
	mov x18, x22
	and x18, x18, #7
	mov w17, #1
	cmp x18, x17
	b.ne .Lc1pM
.Lc1pL:
	adrp x22, :got:ghczmprim_GHCziTypes_True_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziTypes_True_closure]
	add x22, x22, #2
	add x20, x20, #8
	ldr x18, [ x20 ]
	br x18
.Lc1pM:
	adrp x22, :got:ghczmprim_GHCziTypes_False_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziTypes_False_closure]
	add x22, x22, #1
	add x20, x20, #8
	ldr x18, [ x20 ]
	br x18
.Lc1pP:
	mov x24, x18
	mov x23, x17
	adrp x22, .Lr1hF_closure
	add x22, x22, :lo12:.Lr1hF_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size .Lr1hF_info, .-.Lr1hF_info
.section .data
	.balign 8
.Lr1hF_closure:
	.quad	.Lr1hF_info
	.quad	0
.section .data
	.balign 8
	.globl A_zdfEqT_closure
.type A_zdfEqT_closure, @object
A_zdfEqT_closure:
	.quad	ghczmprim_GHCziClasses_CZCEq_con_info
	.quad	.Lr1hE_closure+2
	.quad	.Lr1hF_closure+2
	.quad	0
.section .data
	.balign 8
.Lu1qs_srt:
	.quad	stg_SRT_1_info
	.quad	base_ControlziExceptionziBase_recSelError_closure
	.quad	0
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1qn_str:
	.string "d"
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	.Lu1qs_srt-(A_zdfldZCAZCd_info)+0
	.globl A_zdfldZCAZCd_info
.type A_zdfldZCAZCd_info, @function
A_zdfldZCAZCd_info:
.Lc1qi:
	mov x18, x23
	sub x17, x20, #8
	cmp x17, x28
	b.lo .Lc1qj
.Lc1qk:
	adrp x17, .Lc1qb_info
	add x17, x17, :lo12:.Lc1qb_info
	str x17, [ x20, -8 ]
	mov x22, x18
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1qb
.Lc1qc:
	ldr x18, [ x22 ]
	br x18
	.quad	0
	.long	30
	.long	.Lu1qs_srt-(.Lc1qb_info)+0
.Lc1qb_info:
.Lc1qb:
	mov x18, x22
	and x17, x18, #7
	mov w15, #1
	cmp x17, x15
	b.ne .Lc1qg
.Lc1qf:
	adrp x23, c1qn_str
	add x23, x23, :lo12:c1qn_str
	add x20, x20, #8
	b base_ControlziExceptionziBase_recSelError_info
.Lc1qg:
	ldr x18, [ x18, 14 ]
	mov x17, #65528
	movk x17, #65535, lsl #16
	movk x17, #65535, lsl #32
	movk x17, #65535, lsl #48
	and x22, x18, x17
	add x20, x20, #8
	ldr x18, [ x22 ]
	br x18
.Lc1qj:
	mov x23, x18
	adrp x22, A_zdfldZCAZCd_closure
	add x22, x22, :lo12:A_zdfldZCAZCd_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size A_zdfldZCAZCd_info, .-A_zdfldZCAZCd_info
.section .data
	.balign 8
	.globl A_zdfldZCAZCd_closure
.type A_zdfldZCAZCd_closure, @object
A_zdfldZCAZCd_closure:
	.quad	A_zdfldZCAZCd_info
	.quad	0
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1qW_str:
	.string "s"
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	.Lu1qs_srt-(A_zdfldZCAZCs_info)+0
	.globl A_zdfldZCAZCs_info
.type A_zdfldZCAZCs_info, @function
A_zdfldZCAZCs_info:
.Lc1qR:
	mov x18, x23
	sub x17, x20, #8
	cmp x17, x28
	b.lo .Lc1qS
.Lc1qT:
	adrp x17, .Lc1qK_info
	add x17, x17, :lo12:.Lc1qK_info
	str x17, [ x20, -8 ]
	mov x22, x18
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1qK
.Lc1qL:
	ldr x18, [ x22 ]
	br x18
	.quad	0
	.long	30
	.long	.Lu1qs_srt-(.Lc1qK_info)+0
.Lc1qK_info:
.Lc1qK:
	mov x18, x22
	and x17, x18, #7
	mov w15, #1
	cmp x17, x15
	b.ne .Lc1qP
.Lc1qO:
	adrp x23, c1qW_str
	add x23, x23, :lo12:c1qW_str
	add x20, x20, #8
	b base_ControlziExceptionziBase_recSelError_info
.Lc1qP:
	ldr x18, [ x18, 6 ]
	mov x17, #65528
	movk x17, #65535, lsl #16
	movk x17, #65535, lsl #32
	movk x17, #65535, lsl #48
	and x22, x18, x17
	add x20, x20, #8
	ldr x18, [ x22 ]
	br x18
.Lc1qS:
	mov x23, x18
	adrp x22, A_zdfldZCAZCs_closure
	add x22, x22, :lo12:A_zdfldZCAZCs_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size A_zdfldZCAZCs_info, .-A_zdfldZCAZCs_info
.section .data
	.balign 8
	.globl A_zdfldZCAZCs_closure
.type A_zdfldZCAZCs_closure, @object
A_zdfldZCAZCs_closure:
	.quad	A_zdfldZCAZCs_info
	.quad	0
.section .data
	.balign 8
.Lr1hH_closure:
	.quad	ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	.Lr1hG_bytes
.section .data
	.balign 8
.Lr1hJ_closure:
	.quad	ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	.Lr1hI_bytes
.section .data
	.balign 8
	.globl A_zdtrModule_closure
.type A_zdtrModule_closure, @object
A_zdtrModule_closure:
	.quad	ghczmprim_GHCziTypes_Module_con_info
	.quad	.Lr1hH_closure+1
	.quad	.Lr1hJ_closure+1
	.quad	3
.section .data
	.balign 8
.Lr1hK_closure:
	.quad	ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	ghczmprim_GHCziTypes_zdtcDouble_closure
	.quad	ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hL_closure:
	.quad	ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	ghczmprim_GHCziTypes_zdtcChar_closure
	.quad	ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hM_closure:
	.quad	ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	ghczmprim_GHCziTypes_zdtcInt_closure
	.quad	ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hN_closure:
	.quad	ghczmprim_GHCziTypes_ZC_con_info
	.quad	.Lr1hL_closure+1
	.quad	ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hO_closure:
	.quad	ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	ghczmprim_GHCziTypes_zdtcList_closure
	.quad	.Lr1hN_closure+2
	.quad	0
.section .data
	.balign 8
.Lr1hQ_closure:
	.quad	ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	.Lr1hP_bytes
.section .data
	.balign 8
	.globl A_zdtcT_closure
.type A_zdtcT_closure, @object
A_zdtcT_closure:
	.quad	ghczmprim_GHCziTypes_TyCon_con_info
	.quad	A_zdtrModule_closure+1
	.quad	.Lr1hQ_closure+1
	.quad	ghczmprim_GHCziTypes_krepzdzt_closure
	.quad	489779878035045485
	.quad	-2791301200687604951
	.quad	0
	.quad	0
.section .data
	.balign 8
.Lr1hR_closure:
	.quad	ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	A_zdtcT_closure+1
	.quad	ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hS_closure:
	.quad	ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	.Lr1hM_closure+1
	.quad	.Lr1hR_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hU_closure:
	.quad	ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	.Lr1hT_bytes
.section .data
	.balign 8
	.globl A_zdtczqA_closure
.type A_zdtczqA_closure, @object
A_zdtczqA_closure:
	.quad	ghczmprim_GHCziTypes_TyCon_con_info
	.quad	A_zdtrModule_closure+1
	.quad	.Lr1hU_closure+1
	.quad	.Lr1hS_closure+4
	.quad	4131119868509267208
	.quad	6989093181304870272
	.quad	0
	.quad	0
.section .data
	.balign 8
.Lr1hV_closure:
	.quad	ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	.Lr1hK_closure+1
	.quad	.Lr1hR_closure+1
	.quad	0
.section .data
	.balign 8
.Lr1hW_closure:
	.quad	ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	.Lr1hO_closure+1
	.quad	.Lr1hV_closure+4
	.quad	0
.section .data
	.balign 8
.Lr1hY_closure:
	.quad	ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	.Lr1hX_bytes
.section .data
	.balign 8
	.globl A_zdtczqB_closure
.type A_zdtczqB_closure, @object
A_zdtczqB_closure:
	.quad	ghczmprim_GHCziTypes_TyCon_con_info
	.quad	A_zdtrModule_closure+1
	.quad	.Lr1hY_closure+1
	.quad	.Lr1hW_closure+4
	.quad	5086907636676283934
	.quad	1048340319830340233
	.quad	0
	.quad	0
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	0
	.globl A_csin_info
.type A_csin_info, @function
A_csin_info:
.Lc1rC:
	mov x18, x23
	sub x17, x20, #8
	cmp x17, x28
	b.lo .Lc1rI
.Lc1rJ:
	adrp x17, .Lc1rz_info
	add x17, x17, :lo12:.Lc1rz_info
	str x17, [ x20, -8 ]
	mov x22, x18
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1rz
.Lc1rA:
	ldr x18, [ x22 ]
	br x18
	.quad	0
	.long	30
	.long	0
.Lc1rz_info:
.Lc1rz:
	mov x18, x22
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1rM
.Lc1rL:
	ldr d31, [ x18, 7 ]
	adrp x18, :got:sin
	ldr x18, [x18, :got_lo12:sin]
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	fmov d0, d31
	blr x18
	fmov d31, d0
	ldp x29, x30, [sp], #16
	adrp x18, :got:ghczmprim_GHCziTypes_Dzh_con_info
	ldr x18, [x18, :got_lo12:ghczmprim_GHCziTypes_Dzh_con_info]
	str x18, [ x21, -8 ]
	str d31, [ x21 ]
	sub x18, x21, #7
	mov x22, x18
	add x20, x20, #8
	ldr x18, [ x20 ]
	br x18
.Lc1rI:
	mov x23, x18
	adrp x22, A_csin_closure
	add x22, x22, :lo12:A_csin_closure
	ldr x18, [ x19, -8 ]
	br x18
.Lc1rM:
	mov w17, #16
	str x17, [ x19, 904 ]
	mov x22, x18
	b stg_gc_unpt_r1
	.size A_csin_info, .-A_csin_info
.section .data
	.balign 8
	.globl A_csin_closure
.type A_csin_closure, @object
A_csin_closure:
	.quad	A_csin_info
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	0
	.globl A_q_info
.type A_q_info, @function
A_q_info:
.Lc1s6:
	mov x18, x23
	sub x17, x20, #8
	cmp x17, x28
	b.lo .Lc1se
.Lc1sf:
	adrp x17, .Lc1s3_info
	add x17, x17, :lo12:.Lc1s3_info
	str x17, [ x20, -8 ]
	mov x22, x18
	sub x20, x20, #8
	and x18, x22, #7
	cbnz x18, .Lc1s3
.Lc1s4:
	ldr x18, [ x22 ]
	br x18
	.quad	0
	.long	30
	.long	0
.Lc1s3_info:
.Lc1s3:
	mov x18, x22
	ldr x18, [ x18, 7 ]
	adrp x17, :got:qsort
	ldr x17, [x17, :got_lo12:qsort]
	adrp x15, .Lc1sb_info
	add x15, x15, :lo12:.Lc1sb_info
	str x15, [ x20 ]
	ldr x15, [ x19, 872 ]
	ldr x14, [ x15, 24 ]
	str x20, [ x14, 16 ]
	ldr x14, [ x19, 888 ]
	add x13, x21, #8
	str x13, [ x14, 8 ]
	ldr x13, [ x15, 112 ]
	add x12, x21, #8
	ldr x14, [ x14 ]
	sub x14, x12, x14
	sub x14, x13, x14
	str x14, [ x15, 112 ]
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov w15, #0
	mov x1, x15
	str x18, [ sp, 40 ]
	str x17, [ sp, 32 ]
	bl suspendThread
	mov x18, x0
	ldp x29, x30, [sp], #16
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	ldr x17, [ sp, 40 ]
	mov x0, x17
	str x18, [ sp, 48 ]
	ldr x17, [ sp, 32 ]
	blr x17
	mov x18, x0
	ldp x29, x30, [sp], #16
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	ldr x17, [ sp, 48 ]
	mov x0, x17
	str x18, [ sp, 56 ]
	bl resumeThread
	mov x18, x0
	ldp x29, x30, [sp], #16
	mov x19, x18
	ldr x18, [ x19, 872 ]
	ldr x17, [ x18, 24 ]
	ldr x20, [ x17, 16 ]
	add x28, x17, #192
	mov w17, #0
	str x17, [ x19, 904 ]
	ldr x17, [ x19, 888 ]
	ldr x15, [ x17, 8 ]
	sub x21, x15, #8
	ldr x14, [ x17 ]
	ldr w17, [ x17, 48 ]
	sbfm x17, x17, #0, #31
	lsl x17, x17, #12
	mov w13, #1
	sub x17, x17, x13
	add x17, x14, x17
	str x17, [ x19, 856 ]
	ldr x17, [ x18, 112 ]
	sub x15, x15, x14
	add x17, x17, x15
	str x17, [ x18, 112 ]
	ldr x18, [ sp, 40 ]
	mov x22, x18
	ldr x18, [ x20 ]
	br x18
	.quad	0
	.long	30
	.long	0
.Lc1sb_info:
.Lc1sb:
	mov x18, x22
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1sj
.Lc1si:
	adrp x17, :got:ghczmprim_GHCziTypes_Izh_con_info
	ldr x17, [x17, :got_lo12:ghczmprim_GHCziTypes_Izh_con_info]
	str x17, [ x21, -8 ]
	str x18, [ x21 ]
	sub x18, x21, #7
	mov x22, x18
	add x20, x20, #8
	ldr x18, [ x20 ]
	br x18
.Lc1se:
	mov x23, x18
	adrp x22, A_q_closure
	add x22, x22, :lo12:A_q_closure
	ldr x18, [ x19, -8 ]
	br x18
.Lc1sj:
	mov w17, #16
	str x17, [ x19, 904 ]
	mov x22, x18
	b stg_gc_unbx_r1
	.size A_q_info, .-A_q_info
.section .data
	.balign 8
	.globl A_q_closure
.type A_q_closure, @object
A_q_closure:
	.quad	A_q_info
.section .data
	.balign 8
.Lu1tN_srt:
	.quad	stg_SRT_1_info
	.quad	ghczmprim_GHCziCString_unpackCStringzh_closure
	.quad	0
.section .data
	.balign 8
.Lu1tO_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziBase_zpzp_closure
	.quad	0
.section .data
	.balign 8
.Lu1tP_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziNum_zdfNumInt_closure
	.quad	0
.section .data
	.balign 8
.Lu1tQ_srt:
	.quad	stg_SRT_3_info
	.quad	containerszm0zi6zi8zm8a7d_DataziMapziInternal_lookup_closure
	.quad	ghczmprim_GHCziClasses_zdfOrdInt_closure
	.quad	.Lu1tP_srt
	.quad	0
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1tr_str:
	.string "!"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1tE_str:
	.string "none"
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1tP_srt-(.Ls1lv_info)+0
.Ls1lv_info:
.Lc1th:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1ti
.Lc1tj:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:base_GHCziNum_zdfNumInt_closure
	ldr x23, [x23, :got_lo12:base_GHCziNum_zdfNumInt_closure]
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	str x18, [ x20, -32 ]
	adrp x18, :got:stg_INTLIKE_closure
	ldr x18, [x18, :got_lo12:stg_INTLIKE_closure]
	add x18, x18, #273
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziNum_zp_info
.Lc1ti:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lv_info, .-.Ls1lv_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1tQ_srt-(.Ls1lw_info)+0
.Ls1lw_info:
.Lc1tk:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1tl
.Lc1tm:
	add x21, x21, #24
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1to
.Lc1tn:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x15, .Ls1lv_info
	add x15, x15, :lo12:.Ls1lv_info
	str x15, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x25, x18
	mov x24, x17
	adrp x23, :got:ghczmprim_GHCziClasses_zdfOrdInt_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfOrdInt_closure]
	adrp x22, :got:containerszm0zi6zi8zm8a7d_DataziMapziInternal_lookup_closure
	ldr x22, [x22, :got_lo12:containerszm0zi6zi8zm8a7d_DataziMapziInternal_lookup_closure]
	sub x20, x20, #16
	b stg_ap_ppp_fast
.Lc1to:
	mov w17, #24
	str x17, [ x19, 904 ]
.Lc1tl:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lw_info, .-.Ls1lw_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1lr_info)+0
.Ls1lr_info:
.Lc1ts:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1tt
.Lc1tu:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1tr_str
	add x23, x23, :lo12:c1tr_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1tt:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lr_info, .-.Ls1lr_info
.section .text
	.balign 8
	.quad	4294967301
	.quad	1
	.long	9
	.long	.Lu1tO_srt-(.Ls1lt_info)+0
.Ls1lt_info:
.Lc1tx:
	mov x18, x23
	mov x17, x22
.Lc1tz:
	ldr x17, [ x17, 7 ]
	mov x24, x17
	mov x23, x18
	adrp x22, :got:base_GHCziBase_zpzp_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zpzp_closure]
	b stg_ap_pp_fast
	.size .Ls1lt_info, .-.Ls1lt_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1lq_info)+0
.Ls1lq_info:
.Lc1tF:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1tG
.Lc1tH:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1tE_str
	add x23, x23, :lo12:c1tE_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1tG:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lq_info, .-.Ls1lq_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	4
	.long	14
	.long	0
	.globl A_f_info
.type A_f_info, @function
A_f_info:
.Lc1tI:
	mov x18, x24
	mov x17, x23
.Lc1tK:
	add x21, x21, #80
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1tM
.Lc1tL:
	adrp x15, .Ls1lw_info
	add x15, x15, :lo12:.Ls1lw_info
	str x15, [ x21, -72 ]
	str x17, [ x21, -56 ]
	str x18, [ x21, -48 ]
	sub x18, x21, #72
	adrp x17, .Ls1lr_info
	add x17, x17, :lo12:.Ls1lr_info
	str x17, [ x21, -40 ]
	sub x17, x21, #40
	adrp x15, .Ls1lt_info
	add x15, x15, :lo12:.Ls1lt_info
	str x15, [ x21, -24 ]
	str x17, [ x21, -16 ]
	sub x17, x21, #23
	adrp x15, .Ls1lq_info
	add x15, x15, :lo12:.Ls1lq_info
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x25, x18
	mov x24, x17
	mov x23, x15
	adrp x22, :got:base_DataziMaybe_maybe_closure
	ldr x22, [x22, :got_lo12:base_DataziMaybe_maybe_closure]
	b stg_ap_ppp_fast
.Lc1tM:
	mov w15, #80
	str x15, [ x19, 904 ]
.Lc1tJ:
	mov x24, x18
	mov x23, x17
	adrp x22, A_f_closure
	add x22, x22, :lo12:A_f_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size A_f_info, .-A_f_info
.section .data
	.balign 8
	.globl A_f_closure
.type A_f_closure, @object
A_f_closure:
	.quad	A_f_info
	.quad	base_DataziMaybe_maybe_closure
	.quad	.Lu1tN_srt
	.quad	.Lu1tO_srt
	.quad	.Lu1tQ_srt
	.quad	0
.section .data
	.balign 8
.Lu1vR_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziFloat_zdfFractionalDouble_closure
	.quad	0
.section .data
	.balign 8
.Lu1vS_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziShow_zdfShowInt_closure
	.quad	0
.section .data
	.balign 8
.Lu1vT_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziFloat_zdfNumDouble_closure
	.quad	0
.section .data
	.balign 8
.Lu1vU_srt:
	.quad	stg_SRT_3_info
	.quad	base_GHCziReal_fromIntegral_closure
	.quad	base_GHCziFloat_zdfNumDouble_closure
	.quad	base_GHCziReal_zdfIntegralInt_closure
	.quad	0
.section .data
	.balign 8
.Lu1vV_srt:
	.quad	stg_SRT_2_info
	.quad	.Lu1vT_srt
	.quad	.Lu1vU_srt
	.quad	0
.section .data
	.balign 8
.Lu1vW_srt:
	.quad	stg_SRT_4_info
	.quad	ghczmprim_GHCziClasses_zdfOrdDouble_closure
	.quad	.Lu1vR_srt
	.quad	.Lu1vS_srt
	.quad	.Lu1vV_srt
	.quad	0
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1vU_srt-(.Ls1lE_info)+0
.Ls1lE_info:
.Lc1uP:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1uQ
.Lc1uR:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	mov x25, x18
	adrp x24, :got:base_GHCziFloat_zdfNumDouble_closure
	ldr x24, [x24, :got_lo12:base_GHCziFloat_zdfNumDouble_closure]
	adrp x23, :got:base_GHCziReal_zdfIntegralInt_closure
	ldr x23, [x23, :got_lo12:base_GHCziReal_zdfIntegralInt_closure]
	adrp x22, :got:base_GHCziReal_fromIntegral_closure
	ldr x22, [x22, :got_lo12:base_GHCziReal_fromIntegral_closure]
	sub x20, x20, #16
	b stg_ap_ppp_fast
.Lc1uQ:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lE_info, .-.Ls1lE_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1vT_srt-(.Ls1lD_info)+0
.Ls1lD_info:
.Lc1uX:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1uY
.Lc1uZ:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1v1
.Lc1v0:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x17, :got:ghczmprim_GHCziTypes_Dzh_con_info
	ldr x17, [x17, :got_lo12:ghczmprim_GHCziTypes_Dzh_con_info]
	str x17, [ x21, -8 ]
	mov x17, #0
	movk x17, #0, lsl #16
	movk x17, #0, lsl #32
	movk x17, #16388, lsl #48
	fmov d31, x17
	str d31, [ x21 ]
	sub x17, x21, #7
	adrp x23, :got:base_GHCziFloat_zdfNumDouble_closure
	ldr x23, [x23, :got_lo12:base_GHCziFloat_zdfNumDouble_closure]
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -40 ]
	str x18, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziNum_zt_info
.Lc1v1:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1uY:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lD_info, .-.Ls1lD_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1vV_srt-(.Ls1lF_info)+0
.Ls1lF_info:
.Lc1v2:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1v3
.Lc1v4:
	add x21, x21, #48
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1v6
.Lc1v5:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x15, .Ls1lE_info
	add x15, x15, :lo12:.Ls1lE_info
	str x15, [ x21, -40 ]
	str x18, [ x21, -24 ]
	sub x18, x21, #40
	adrp x15, .Ls1lD_info
	add x15, x15, :lo12:.Ls1lD_info
	str x15, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	adrp x23, :got:base_GHCziFloat_zdfNumDouble_closure
	ldr x23, [x23, :got_lo12:base_GHCziFloat_zdfNumDouble_closure]
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziNum_zp_info
.Lc1v6:
	mov w17, #48
	str x17, [ x19, 904 ]
.Lc1v3:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lF_info, .-.Ls1lF_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1vS_srt-(.Ls1lB_info)+0
.Ls1lB_info:
.Lc1vb:
	mov x18, x22
	sub x17, x20, #32
	cmp x17, x28
	b.lo .Lc1vc
.Lc1vd:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:base_GHCziShow_zdfShowInt_closure
	ldr x23, [x23, :got_lo12:base_GHCziShow_zdfShowInt_closure]
	adrp x17, :got:stg_ap_p_info
	ldr x17, [x17, :got_lo12:stg_ap_p_info]
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #32
	b base_GHCziShow_show_info
.Lc1vc:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lB_info, .-.Ls1lB_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1vR_srt-(.Ls1lJ_info)+0
.Ls1lJ_info:
.Lc1vo:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1vp
.Lc1vq:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x23, :got:base_GHCziFloat_zdfFractionalDouble_closure
	ldr x23, [x23, :got_lo12:base_GHCziFloat_zdfFractionalDouble_closure]
	adrp x15, :got:stg_ap_pp_info
	ldr x15, [x15, :got_lo12:stg_ap_pp_info]
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziReal_zs_info
.Lc1vp:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lJ_info, .-.Ls1lJ_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	.Lu1vW_srt-(A_g_info)+0
	.globl A_g_info
.type A_g_info, @function
A_g_info:
.Lc1vv:
	mov x18, x24
	mov x17, x23
	sub x15, x20, #56
	cmp x15, x28
	b.lo .Lc1vw
.Lc1vx:
	adrp x15, .Lc1uC_info
	add x15, x15, :lo12:.Lc1uC_info
	str x15, [ x20, -16 ]
	mov x22, x17
	str x18, [ x20, -8 ]
	sub x20, x20, #16
	and x18, x22, #7
	cbnz x18, .Lc1uC
.Lc1uD:
	ldr x18, [ x22 ]
	br x18
	.quad	1
	.long	30
	.long	.Lu1vW_srt-(.Lc1uC_info)+0
.Lc1uC_info:
.Lc1uC:
	ldr x18, [ x20, 8 ]
	mov x17, x22
	and x15, x17, #7
	mov w14, #1
	cmp x15, x14
	b.ne .Lc1vt
.Lc1vs:
	add x21, x21, #80
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1vB
.Lc1vA:
	ldr x17, [ x17, 7 ]
	adrp x15, .Ls1lF_info
	add x15, x15, :lo12:.Ls1lF_info
	str x15, [ x21, -72 ]
	str x18, [ x21, -56 ]
	str x17, [ x21, -48 ]
	sub x18, x21, #72
	adrp x15, .Ls1lB_info
	add x15, x15, :lo12:.Ls1lB_info
	str x15, [ x21, -40 ]
	str x17, [ x21, -24 ]
	sub x17, x21, #40
	adrp x15, A_B_con_info
	add x15, x15, :lo12:A_B_con_info
	str x15, [ x21, -16 ]
	str x17, [ x21, -8 ]
	str x18, [ x21 ]
	sub x18, x21, #14
	mov x22, x18
	add x20, x20, #16
	ldr x18, [ x20 ]
	br x18
	.quad	3
	.long	30
	.long	.Lu1vR_srt-(.Lc1vg_info)+0
.Lc1vg_info:
.Lc1vg:
	ldr x18, [ x20, 24 ]
	ldr x17, [ x20, 16 ]
	ldr x15, [ x20, 8 ]
	mov x14, x22
	and x13, x14, #7
	mov w12, #1
	cmp x13, x12
	b.ne .Lc1vM
.Lc1vF:
	add x21, x21, #56
	ldr x13, [ x19, 856 ]
	cmp x21, x13
	b.hi .Lc1vI
.Lc1vH:
	adrp x14, .Ls1lJ_info
	add x14, x14, :lo12:.Ls1lJ_info
	str x14, [ x21, -48 ]
	str x15, [ x21, -32 ]
	str x18, [ x21, -24 ]
	sub x18, x21, #48
	adrp x15, A_B_con_info
	add x15, x15, :lo12:A_B_con_info
	str x15, [ x21, -16 ]
	str x17, [ x21, -8 ]
	str x18, [ x21 ]
	sub x18, x21, #14
	mov x22, x18
	add x20, x20, #32
	ldr x18, [ x20 ]
	br x18
.Lc1vt:
	ldr x15, [ x17, 6 ]
	ldr x17, [ x17, 14 ]
	adrp x14, .Lc1vg_info
	add x14, x14, :lo12:.Lc1vg_info
	str x14, [ x20, -16 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfOrdDouble_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfOrdDouble_closure]
	adrp x14, :got:stg_ap_pp_info
	ldr x14, [x14, :got_lo12:stg_ap_pp_info]
	str x14, [ x20, -40 ]
	str x18, [ x20, -32 ]
	str x17, [ x20, -24 ]
	str x17, [ x20, -8 ]
	str x15, [ x20 ]
	sub x20, x20, #40
	b ghczmprim_GHCziClasses_zg_info
.Lc1vw:
	mov x24, x18
	mov x23, x17
	adrp x22, A_g_closure
	add x22, x22, :lo12:A_g_closure
	ldr x18, [ x19, -8 ]
	br x18
.Lc1vB:
	mov w18, #80
	str x18, [ x19, 904 ]
	mov x22, x17
	b stg_gc_unpt_r1
.Lc1vI:
	mov w18, #56
	str x18, [ x19, 904 ]
	mov x22, x14
	b stg_gc_unpt_r1
.Lc1vM:
	add x21, x21, #16
	ldr x18, [ x19, 856 ]
	cmp x21, x18
	b.hi .Lc1vP
.Lc1vO:
	adrp x18, A_A_con_info
	add x18, x18, :lo12:A_A_con_info
	str x18, [ x21, -8 ]
	adrp x18, :got:stg_INTLIKE_closure
	ldr x18, [x18, :got_lo12:stg_INTLIKE_closure]
	add x18, x18, #369
	str x18, [ x21 ]
	sub x18, x21, #7
	mov x22, x18
	add x20, x20, #32
	ldr x18, [ x20 ]
	br x18
.Lc1vP:
	mov w18, #16
	str x18, [ x19, 904 ]
	mov x22, x14
	b stg_gc_unpt_r1
	.size A_g_info, .-A_g_info
.section .data
	.balign 8
	.globl A_g_closure
.type A_g_closure, @object
A_g_closure:
	.quad	A_g_info
	.quad	0
.section .data
	.balign 8
.Lu1xg_srt:
	.quad	stg_SRT_2_info
	.quad	base_GHCziShow_zdfShowChar_closure
	.quad	base_GHCziShow_zdfShowList_closure
	.quad	0
.section .text
	.balign 8
	.quad	0
	.long	21
	.long	.Lu1xg_srt-(.Lr1hZ_info)+0
.Lr1hZ_info:
.Lc1xd:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1xe
.Lc1xf:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x18
	str x18, [ sp, 32 ]
	bl newCAF
	mov x18, x0
	ldp x29, x30, [sp], #16
	cbz x18, .Lc1xc
.Lc1xb:
	adrp x17, :got:stg_bh_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_bh_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, :got:base_GHCziShow_zdfShowChar_closure
	ldr x23, [x23, :got_lo12:base_GHCziShow_zdfShowChar_closure]
	adrp x22, :got:base_GHCziShow_zdfShowList_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_zdfShowList_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1xc:
	ldr x18, [ sp, 16 ]
	ldr x18, [ x18 ]
	br x18
.Lc1xe:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Lr1hZ_info, .-.Lr1hZ_info
.section .data
	.balign 8
.Lr1hZ_closure:
	.quad	.Lr1hZ_info
	.quad	0
	.quad	0
	.quad	0
.section .data
	.balign 8
.Lu1AK_srt:
	.quad	stg_SRT_1_info
	.quad	ghczmprim_GHCziClasses_zdfOrdInt_closure
	.quad	0
.section .data
	.balign 8
.Lu1AL_srt:
	.quad	stg_SRT_2_info
	.quad	base_GHCziShow_showString_closure
	.quad	.Lu1tN_srt
	.quad	0
.section .data
	.balign 8
.Lu1AM_srt:
	.quad	stg_SRT_1_info
	.quad	base_GHCziFloat_zdfShowDouble_closure
	.quad	0
.section .data
	.balign 8
.Lu1AN_srt:
	.quad	stg_SRT_3_info
	.quad	base_GHCziBase_zi_closure
	.quad	.Lu1AL_srt
	.quad	.Lu1AM_srt
	.quad	0
.section .data
	.balign 8
.Lu1AO_srt:
	.quad	stg_SRT_2_info
	.quad	base_GHCziShow_showCommaSpace_closure
	.quad	.Lu1AN_srt
	.quad	0
.section .data
	.balign 8
.Lu1AP_srt:
	.quad	stg_SRT_2_info
	.quad	.Lr1hZ_closure
	.quad	.Lu1AO_srt
	.quad	0
.section .data
	.balign 8
.Lu1AQ_srt:
	.quad	stg_SRT_3_info
	.quad	base_GHCziBase_zi_closure
	.quad	.Lu1vS_srt
	.quad	.Lu1AL_srt
	.quad	0
.section .data
	.balign 8
.Lu1AR_srt:
	.quad	stg_SRT_4_info
	.quad	base_GHCziShow_showParen_closure
	.quad	.Lu1AK_srt
	.quad	.Lu1AP_srt
	.quad	.Lu1AQ_srt
	.quad	0
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1xR_str:
	.string "A "
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1yK_str:
	.string "}"
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1zd_str:
	.string "d = "
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1zQ_str:
	.string "s = "
.section .rodata.str,"aMS",@progbits,1
	.balign 8
c1Ac_str:
	.string "B {"
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1vS_srt-(.Ls1lU_info)+0
.Ls1lU_info:
.Lc1xG:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1xH
.Lc1xI:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:base_GHCziShow_zdfShowInt_closure
	ldr x23, [x23, :got_lo12:base_GHCziShow_zdfShowInt_closure]
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	adrp x17, :got:stg_INTLIKE_closure
	ldr x17, [x17, :got_lo12:stg_INTLIKE_closure]
	add x17, x17, #433
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziShow_showsPrec_info
.Lc1xH:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lU_info, .-.Ls1lU_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1lR_info)+0
.Ls1lR_info:
.Lc1xS:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1xT
.Lc1xU:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1xR_str
	add x23, x23, :lo12:c1xR_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1xT:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lR_info, .-.Ls1lR_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1AL_srt-(.Ls1lS_info)+0
.Ls1lS_info:
.Lc1xV:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1xW
.Lc1xX:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1xZ
.Lc1xY:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x18, .Ls1lR_info
	add x18, x18, :lo12:.Ls1lR_info
	str x18, [ x21, -8 ]
	sub x18, x21, #8
	mov x23, x18
	adrp x22, :got:base_GHCziShow_showString_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showString_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1xZ:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1xW:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lS_info, .-.Ls1lS_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AQ_srt-(.Ls1lV_info)+0
.Ls1lV_info:
.Lc1y0:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1y1
.Lc1y2:
	add x21, x21, #40
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1y4
.Lc1y3:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x17, .Ls1lU_info
	add x17, x17, :lo12:.Ls1lU_info
	str x17, [ x21, -32 ]
	str x18, [ x21, -16 ]
	sub x18, x21, #32
	adrp x17, .Ls1lS_info
	add x17, x17, :lo12:.Ls1lS_info
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1y4:
	mov w17, #40
	str x17, [ x19, 904 ]
.Lc1y1:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lV_info, .-.Ls1lV_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AK_srt-(.Ls1lQ_info)+0
.Ls1lQ_info:
.Lc1y9:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1ya
.Lc1yb:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfOrdInt_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfOrdInt_closure]
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	str x18, [ x20, -32 ]
	adrp x18, :got:stg_INTLIKE_closure
	ldr x18, [x18, :got_lo12:stg_INTLIKE_closure]
	add x18, x18, #433
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b ghczmprim_GHCziClasses_zgze_info
.Lc1ya:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lQ_info, .-.Ls1lQ_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1ma_info)+0
.Ls1ma_info:
.Lc1yL:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1yM
.Lc1yN:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1yK_str
	add x23, x23, :lo12:c1yK_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1yM:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1ma_info, .-.Ls1ma_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1AL_srt-(.Ls1mb_info)+0
.Ls1mb_info:
.Lc1yO:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1yP
.Lc1yQ:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1yS
.Lc1yR:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x18, .Ls1ma_info
	add x18, x18, :lo12:.Ls1ma_info
	str x18, [ x21, -8 ]
	sub x18, x21, #8
	mov x23, x18
	adrp x22, :got:base_GHCziShow_showString_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showString_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1yS:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1yP:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1mb_info, .-.Ls1mb_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AM_srt-(.Ls1m9_info)+0
.Ls1m9_info:
.Lc1yX:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1yY
.Lc1yZ:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:base_GHCziFloat_zdfShowDouble_closure
	ldr x23, [x23, :got_lo12:base_GHCziFloat_zdfShowDouble_closure]
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	adrp x17, :got:stg_INTLIKE_closure
	ldr x17, [x17, :got_lo12:stg_INTLIKE_closure]
	add x17, x17, #257
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziShow_showsPrec_info
.Lc1yY:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m9_info, .-.Ls1m9_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AN_srt-(.Ls1mc_info)+0
.Ls1mc_info:
.Lc1z0:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1z1
.Lc1z2:
	add x21, x21, #40
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1z4
.Lc1z3:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x17, .Ls1mb_info
	add x17, x17, :lo12:.Ls1mb_info
	str x17, [ x21, -32 ]
	sub x17, x21, #32
	adrp x15, .Ls1m9_info
	add x15, x15, :lo12:.Ls1m9_info
	str x15, [ x21, -16 ]
	str x18, [ x21 ]
	sub x18, x21, #16
	mov x24, x17
	mov x23, x18
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1z4:
	mov w17, #40
	str x17, [ x19, 904 ]
.Lc1z1:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1mc_info, .-.Ls1mc_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1m6_info)+0
.Ls1m6_info:
.Lc1ze:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zf
.Lc1zg:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1zd_str
	add x23, x23, :lo12:c1zd_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1zf:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m6_info, .-.Ls1m6_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1AL_srt-(.Ls1m7_info)+0
.Ls1m7_info:
.Lc1zh:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zi
.Lc1zj:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1zl
.Lc1zk:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x18, .Ls1m6_info
	add x18, x18, :lo12:.Ls1m6_info
	str x18, [ x21, -8 ]
	sub x18, x21, #8
	mov x23, x18
	adrp x22, :got:base_GHCziShow_showString_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showString_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1zl:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1zi:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m7_info, .-.Ls1m7_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AN_srt-(.Ls1md_info)+0
.Ls1md_info:
.Lc1zm:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zn
.Lc1zo:
	add x21, x21, #40
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1zq
.Lc1zp:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x17, .Ls1mc_info
	add x17, x17, :lo12:.Ls1mc_info
	str x17, [ x21, -32 ]
	str x18, [ x21, -16 ]
	sub x18, x21, #32
	adrp x17, .Ls1m7_info
	add x17, x17, :lo12:.Ls1m7_info
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1zq:
	mov w17, #40
	str x17, [ x19, 904 ]
.Lc1zn:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1md_info, .-.Ls1md_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AO_srt-(.Ls1me_info)+0
.Ls1me_info:
.Lc1zr:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zs
.Lc1zt:
	add x21, x21, #24
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1zv
.Lc1zu:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x17, .Ls1md_info
	add x17, x17, :lo12:.Ls1md_info
	str x17, [ x21, -16 ]
	str x18, [ x21 ]
	sub x18, x21, #16
	mov x24, x18
	adrp x23, :got:base_GHCziShow_showCommaSpace_closure
	ldr x23, [x23, :got_lo12:base_GHCziShow_showCommaSpace_closure]
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1zv:
	mov w17, #24
	str x17, [ x19, 904 ]
.Lc1zs:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1me_info, .-.Ls1me_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lr1hZ_closure-(.Ls1m5_info)+0
.Ls1m5_info:
.Lc1zA:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1zB
.Lc1zC:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, .Lr1hZ_closure
	add x23, x23, :lo12:.Lr1hZ_closure
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	adrp x17, :got:stg_INTLIKE_closure
	ldr x17, [x17, :got_lo12:stg_INTLIKE_closure]
	add x17, x17, #257
	str x17, [ x20, -32 ]
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b base_GHCziShow_showsPrec_info
.Lc1zB:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m5_info, .-.Ls1m5_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1AP_srt-(.Ls1mf_info)+0
.Ls1mf_info:
.Lc1zD:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zE
.Lc1zF:
	add x21, x21, #48
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1zH
.Lc1zG:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x15, .Ls1me_info
	add x15, x15, :lo12:.Ls1me_info
	str x15, [ x21, -40 ]
	str x17, [ x21, -24 ]
	sub x17, x21, #40
	adrp x15, .Ls1m5_info
	add x15, x15, :lo12:.Ls1m5_info
	str x15, [ x21, -16 ]
	str x18, [ x21 ]
	sub x18, x21, #16
	mov x24, x17
	mov x23, x18
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1zH:
	mov w17, #48
	str x17, [ x19, 904 ]
.Lc1zE:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1mf_info, .-.Ls1mf_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1m2_info)+0
.Ls1m2_info:
.Lc1zR:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zS
.Lc1zT:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1zQ_str
	add x23, x23, :lo12:c1zQ_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1zS:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m2_info, .-.Ls1m2_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1AL_srt-(.Ls1m3_info)+0
.Ls1m3_info:
.Lc1zU:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1zV
.Lc1zW:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1zY
.Lc1zX:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x18, .Ls1m2_info
	add x18, x18, :lo12:.Ls1m2_info
	str x18, [ x21, -8 ]
	sub x18, x21, #8
	mov x23, x18
	adrp x22, :got:base_GHCziShow_showString_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showString_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1zY:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1zV:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m3_info, .-.Ls1m3_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1AP_srt-(.Ls1mg_info)+0
.Ls1mg_info:
.Lc1zZ:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1A0
.Lc1A1:
	add x21, x21, #48
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1A3
.Lc1A2:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x15, .Ls1mf_info
	add x15, x15, :lo12:.Ls1mf_info
	str x15, [ x21, -40 ]
	str x17, [ x21, -24 ]
	str x18, [ x21, -16 ]
	sub x18, x21, #40
	adrp x17, .Ls1m3_info
	add x17, x17, :lo12:.Ls1m3_info
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1A3:
	mov w17, #48
	str x17, [ x19, 904 ]
.Lc1A0:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1mg_info, .-.Ls1mg_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1tN_srt-(.Ls1m0_info)+0
.Ls1m0_info:
.Lc1Ad:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1Ae
.Lc1Af:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x23, c1Ac_str
	add x23, x23, :lo12:c1Ac_str
	adrp x22, :got:ghczmprim_GHCziCString_unpackCStringzh_closure
	ldr x22, [x22, :got_lo12:ghczmprim_GHCziCString_unpackCStringzh_closure]
	sub x20, x20, #16
	b stg_ap_n_fast
.Lc1Ae:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m0_info, .-.Ls1m0_info
.section .text
	.balign 8
	.quad	0
	.long	15
	.long	.Lu1AL_srt-(.Ls1m1_info)+0
.Ls1m1_info:
.Lc1Ag:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1Ah
.Lc1Ai:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1Ak
.Lc1Aj:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	adrp x18, .Ls1m0_info
	add x18, x18, :lo12:.Ls1m0_info
	str x18, [ x21, -8 ]
	sub x18, x21, #8
	mov x23, x18
	adrp x22, :got:base_GHCziShow_showString_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showString_closure]
	sub x20, x20, #16
	b stg_ap_p_fast
.Lc1Ak:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1Ah:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1m1_info, .-.Ls1m1_info
.section .text
	.balign 8
	.quad	2
	.long	18
	.long	.Lu1AP_srt-(.Ls1mh_info)+0
.Ls1mh_info:
.Lc1Al:
	mov x18, x22
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1Am
.Lc1An:
	add x21, x21, #48
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1Ap
.Lc1Ao:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x17, [ x18, 16 ]
	ldr x18, [ x18, 24 ]
	adrp x15, .Ls1mg_info
	add x15, x15, :lo12:.Ls1mg_info
	str x15, [ x21, -40 ]
	str x17, [ x21, -24 ]
	str x18, [ x21, -16 ]
	sub x18, x21, #40
	adrp x17, .Ls1m1_info
	add x17, x17, :lo12:.Ls1m1_info
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziBase_zi_closure
	ldr x22, [x22, :got_lo12:base_GHCziBase_zi_closure]
	sub x20, x20, #16
	b stg_ap_pp_fast
.Lc1Ap:
	mov w17, #48
	str x17, [ x19, 904 ]
.Lc1Am:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1mh_info, .-.Ls1mh_info
.section .text
	.balign 8
	.quad	1
	.long	16
	.long	.Lu1AK_srt-(.Ls1lZ_info)+0
.Ls1lZ_info:
.Lc1Au:
	mov x18, x22
	sub x17, x20, #40
	cmp x17, x28
	b.lo .Lc1Av
.Lc1Aw:
	adrp x17, :got:stg_upd_frame_info
	ldr x17, [x17, :got_lo12:stg_upd_frame_info]
	str x17, [ x20, -16 ]
	str x18, [ x20, -8 ]
	ldr x18, [ x18, 16 ]
	adrp x23, :got:ghczmprim_GHCziClasses_zdfOrdInt_closure
	ldr x23, [x23, :got_lo12:ghczmprim_GHCziClasses_zdfOrdInt_closure]
	adrp x17, :got:stg_ap_pp_info
	ldr x17, [x17, :got_lo12:stg_ap_pp_info]
	str x17, [ x20, -40 ]
	str x18, [ x20, -32 ]
	adrp x18, :got:stg_INTLIKE_closure
	ldr x18, [x18, :got_lo12:stg_INTLIKE_closure]
	add x18, x18, #433
	str x18, [ x20, -24 ]
	sub x20, x20, #40
	b ghczmprim_GHCziClasses_zgze_info
.Lc1Av:
	mov x22, x18
	ldr x18, [ x19, -16 ]
	br x18
	.size .Ls1lZ_info, .-.Ls1lZ_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	.Lu1AR_srt-(.Lr1i0_info)+0
.Lr1i0_info:
.Lc1AB:
	mov x18, x24
	mov x17, x23
	sub x15, x20, #16
	cmp x15, x28
	b.lo .Lc1AC
.Lc1AD:
	adrp x15, .Lc1xt_info
	add x15, x15, :lo12:.Lc1xt_info
	str x15, [ x20, -16 ]
	mov x22, x18
	str x17, [ x20, -8 ]
	sub x20, x20, #16
	and x18, x22, #7
	cbnz x18, .Lc1xt
.Lc1xu:
	ldr x18, [ x22 ]
	br x18
	.quad	1
	.long	30
	.long	.Lu1AR_srt-(.Lc1xt_info)+0
.Lc1xt_info:
.Lc1xt:
	ldr x17, [ x20, 8 ]
	mov x18, x22
	and x15, x18, #7
	mov w14, #1
	cmp x15, x14
	b.ne .Lc1Az
.Lc1Ay:
	add x21, x21, #48
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1AG
.Lc1AF:
	ldr x18, [ x18, 7 ]
	adrp x15, .Ls1lV_info
	add x15, x15, :lo12:.Ls1lV_info
	str x15, [ x21, -40 ]
	str x18, [ x21, -24 ]
	sub x18, x21, #40
	adrp x15, .Ls1lQ_info
	add x15, x15, :lo12:.Ls1lQ_info
	str x15, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziShow_showParen_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showParen_closure]
	add x20, x20, #16
	b stg_ap_pp_fast
.Lc1Az:
	add x21, x21, #56
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1AJ
.Lc1AI:
	ldr x15, [ x18, 6 ]
	ldr x18, [ x18, 14 ]
	adrp x14, .Ls1mh_info
	add x14, x14, :lo12:.Ls1mh_info
	str x14, [ x21, -48 ]
	str x18, [ x21, -32 ]
	str x15, [ x21, -24 ]
	sub x18, x21, #48
	adrp x15, .Ls1lZ_info
	add x15, x15, :lo12:.Ls1lZ_info
	str x15, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x24, x18
	mov x23, x17
	adrp x22, :got:base_GHCziShow_showParen_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showParen_closure]
	add x20, x20, #16
	b stg_ap_pp_fast
.Lc1AC:
	mov x24, x18
	mov x23, x17
	adrp x22, .Lr1i0_closure
	add x22, x22, :lo12:.Lr1i0_closure
	ldr x18, [ x19, -8 ]
	br x18
.Lc1AG:
	mov w17, #48
	str x17, [ x19, 904 ]
	mov x22, x18
	b stg_gc_unpt_r1
.Lc1AJ:
	mov w17, #56
	str x17, [ x19, 904 ]
	mov x22, x18
	b stg_gc_unpt_r1
	.size .Lr1i0_info, .-.Lr1i0_info
.section .data
	.balign 8
.Lr1i0_closure:
	.quad	.Lr1i0_info
	.quad	0
.section .text
	.balign 8
	.quad	4294967301
	.quad	1
	.long	9
	.long	.Lr1i0_closure-(.Ls1ml_info)+0
.Ls1ml_info:
.Lc1E7:
	mov x18, x23
	mov x17, x22
.Lc1E9:
	ldr x17, [ x17, 7 ]
	mov x24, x18
	mov x23, x17
	b .Lr1i0_info
	.size .Ls1ml_info, .-.Ls1ml_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	2
	.long	14
	.long	0
.Lr1i1_info:
.Lc1Ea:
	mov x18, x24
	mov x17, x23
.Lc1Ec:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1Ee
.Lc1Ed:
	adrp x15, .Ls1ml_info
	add x15, x15, :lo12:.Ls1ml_info
	str x15, [ x21, -8 ]
	adrp x15, :got:stg_INTLIKE_closure
	ldr x15, [x15, :got_lo12:stg_INTLIKE_closure]
	add x15, x15, #257
	str x15, [ x21 ]
	sub x15, x21, #7
	mov x25, x18
	mov x24, x17
	mov x23, x15
	adrp x22, :got:base_GHCziShow_showListzuzu_closure
	ldr x22, [x22, :got_lo12:base_GHCziShow_showListzuzu_closure]
	b stg_ap_ppp_fast
.Lc1Ee:
	mov w15, #16
	str x15, [ x19, 904 ]
.Lc1Eb:
	mov x24, x18
	mov x23, x17
	adrp x22, .Lr1i1_closure
	add x22, x22, :lo12:.Lr1i1_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size .Lr1i1_info, .-.Lr1i1_info
.section .data
	.balign 8
.Lr1i1_closure:
	.quad	.Lr1i1_info
	.quad	base_GHCziShow_showListzuzu_closure
	.quad	.Lr1i0_closure
	.quad	0
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	.Lr1i0_closure-(.Lr1i2_info)+0
.Lr1i2_info:
.Lc1Et:
	mov x18, x23
	sub x17, x20, #16
	cmp x17, x28
	b.lo .Lc1Eu
.Lc1Ev:
	mov x24, x18
	adrp x23, :got:stg_INTLIKE_closure
	ldr x23, [x23, :got_lo12:stg_INTLIKE_closure]
	add x23, x23, #257
	adrp x18, :got:stg_ap_p_info
	ldr x18, [x18, :got_lo12:stg_ap_p_info]
	str x18, [ x20, -16 ]
	adrp x18, :got:ghczmprim_GHCziTypes_ZMZN_closure
	ldr x18, [x18, :got_lo12:ghczmprim_GHCziTypes_ZMZN_closure]
	add x18, x18, #1
	str x18, [ x20, -8 ]
	sub x20, x20, #16
	b .Lr1i0_info
.Lc1Eu:
	mov x23, x18
	adrp x22, .Lr1i2_closure
	add x22, x22, :lo12:.Lr1i2_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size .Lr1i2_info, .-.Lr1i2_info
.section .data
	.balign 8
.Lr1i2_closure:
	.quad	.Lr1i2_info
	.quad	0
.section .data
	.balign 8
	.globl A_zdfShowT_closure
.type A_zdfShowT_closure, @object
A_zdfShowT_closure:
	.quad	base_GHCziShow_CZCShow_con_info
	.quad	.Lr1i0_closure+2
	.quad	.Lr1i2_closure+1
	.quad	.Lr1i1_closure+2
	.quad	0
.section .text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	0
	.globl A_A_info
.type A_A_info, @function
A_A_info:
.Lc1EJ:
	mov x18, x23
.Lc1EL:
	add x21, x21, #16
	ldr x17, [ x19, 856 ]
	cmp x21, x17
	b.hi .Lc1EN
.Lc1EM:
	adrp x17, A_A_con_info
	add x17, x17, :lo12:A_A_con_info
	str x17, [ x21, -8 ]
	str x18, [ x21 ]
	sub x18, x21, #7
	mov x22, x18
	ldr x18, [ x20 ]
	br x18
.Lc1EN:
	mov w17, #16
	str x17, [ x19, 904 ]
.Lc1EK:
	mov x23, x18
	adrp x22, A_A_closure
	add x22, x22, :lo12:A_A_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size A_A_info, .-A_A_info
.section .data
	.balign 8
	.globl A_A_closure
.type A_A_closure, @object
A_A_closure:
	.quad	A_A_info
.section .text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	0
	.globl A_B_info
.type A_B_info, @function
A_B_info:
.Lc1F1:
	mov x18, x24
	mov x17, x23
.Lc1F3:
	add x21, x21, #24
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi .Lc1F5
.Lc1F4:
	adrp x15, A_B_con_info
	add x15, x15, :lo12:A_B_con_info
	str x15, [ x21, -16 ]
	str x17, [ x21, -8 ]
	str x18, [ x21 ]
	sub x18, x21, #14
	mov x22, x18
	ldr x18, [ x20 ]
	br x18
.Lc1F5:
	mov w15, #24
	str x15, [ x19, 904 ]
.Lc1F2:
	mov x24, x18
	mov x23, x17
	adrp x22, A_B_closure
	add x22, x22, :lo12:A_B_closure
	ldr x18, [ x19, -8 ]
	br x18
	.size A_B_info, .-A_B_info
.section .data
	.balign 8
	.globl A_B_closure
.type A_B_closure, @object
A_B_closure:
	.quad	A_B_info
.section .rodata.str,"aMS",@progbits,1
	.balign 8
i1Ff_str:
	.string "main:A.A"
.section .text
	.balign 8
	.quad	i1Ff_str-(A_A_con_info)+0
	.quad	1
	.long	2
	.long	0
	.globl A_A_con_info
.type A_A_con_info, @object
A_A_con_info:
.Lc1Fe:
	add x22, x22, #1
	ldr x18, [ x20 ]
	br x18
	.size A_A_con_info, .-A_A_con_info
.section .rodata.str,"aMS",@progbits,1
	.balign 8
i1Fl_str:
	.string "main:A.B"
.section .text
	.balign 8
	.quad	i1Fl_str-(A_B_con_info)+0
	.quad	2
	.long	4
	.long	1
	.globl A_B_con_info
.type A_B_con_info, @object
A_B_con_info:
.Lc1Fk:
	add x22, x22, #2
	ldr x18, [ x20 ]
	br x18
	.size A_B_con_info, .-A_B_con_info
.section .note.GNU-stack,"",@progbits
.ident "GHC 9.8.4"
