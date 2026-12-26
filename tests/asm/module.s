.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18Z_bytes:
	.string "'C"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18V_bytes:
	.string "'B"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18S_bytes:
	.string "'A"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18P_bytes:
	.string "T"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18I_bytes:
	.string "A"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_Lr18G_bytes:
	.string "main"
.data
	.balign 8
_Lu1dT_srt:
	.quad	_stg_SRT_2_info
	.quad	_ghczmprim_GHCziClasses_zdfOrdChar_closure
	.quad	_ghczmprim_GHCziClasses_zdfOrdList_closure
	.quad	0
.text
	.balign 8
	.quad	0
	.long	21
	.long	_Lu1dT_srt-(_Lr18q_info)+0
_Lr18q_info:
Lc1dQ:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1dR
Lc1dS:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x17
	str x17, [ sp, 32 ]
	bl _newCAF
	mov x17, x0
	ldp x29, x30, [sp], #16
	cbz x17, Lc1dP
Lc1dO:
	adrp x15, _stg_bh_upd_frame_info@page
	add x15, x15, _stg_bh_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdChar_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdChar_closure@pageoff
	adrp x22, _ghczmprim_GHCziClasses_zdfOrdList_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_zdfOrdList_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1dP:
	ldr x17, [ sp, 16 ]
	ldr x17, [ x17 ]
	br x17
Lc1dR:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.data
	.balign 8
_Lr18q_closure:
	.quad	_Lr18q_info
	.quad	0
	.quad	0
	.quad	0
.data
	.balign 8
_Lu1fq_srt:
	.quad	_stg_SRT_1_info
	.quad	_ghczmprim_GHCziClasses_zdfOrdDouble_closure
	.quad	0
.data
	.balign 8
_Lu1fr_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lr18q_closure
	.quad	_Lu1fq_srt
	.quad	0
.data
	.balign 8
_Lu1fs_srt:
	.quad	_stg_SRT_1_info
	.quad	_ghczmprim_GHCziClasses_zdfOrdInt_closure
	.quad	0
.data
	.balign 8
_Lu1ft_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lu1fr_srt
	.quad	_Lu1fs_srt
	.quad	0
.text
	.balign 8
	.quad	8589934607
	.quad	1
	.long	14
	.long	0
_Lr18r_info:
Lc1ee:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #48
	cmp x14, x28
	b.lo Lc1ef
Lc1eg:
	adrp x14, _Lc1e6_info@page
	add x14, x14, _Lc1e6_info@pageoff
	str x14, [ x20, -16 ]
	mov x22, x15
	str x17, [ x20, -8 ]
	sub x20, x20, #16
	and x17, x22, #7
	cbnz x17, Lc1e6
Lc1e7:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1ft_srt-(_Lc1e6_info)+0
_Lc1e6_info:
Lc1e6:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1fn
Lc1ec:
	ldr x14, [ x15, 5 ]
	ldr x15, [ x15, 13 ]
	adrp x13, _Lc1eR_info@page
	add x13, x13, _Lc1eR_info@pageoff
	str x13, [ x20, -8 ]
	mov x22, x17
	str x15, [ x20 ]
	str x14, [ x20, 8 ]
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1eR
Lc1eT:
	ldr x17, [ x22 ]
	br x17
Lu1fn:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1ea
Lc1eb:
	ldr x15, [ x15, 6 ]
	adrp x14, _Lc1ey_info@page
	add x14, x14, _Lc1ey_info@pageoff
	str x14, [ x20 ]
	mov x22, x17
	str x15, [ x20, 8 ]
	and x17, x22, #7
	cbnz x17, Lc1ey
Lc1eA:
	ldr x17, [ x22 ]
	br x17
Lc1ea:
	adrp x15, _Lc1ej_info@page
	add x15, x15, _Lc1ej_info@pageoff
	str x15, [ x20, 8 ]
	mov x22, x17
	add x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1ej
Lc1el:
	ldr x17, [ x22 ]
	br x17
Lc1ef:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18r_closure@page
	add x22, x22, _Lr18r_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
	.quad	0
	.long	30
	.long	0
_Lc1ej_info:
Lc1ej:
	mov x17, x22
	and x17, x17, #7
	mov w15, #1
	cmp x17, x15
	b.ne Lc1er
Lc1ev:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
Lc1er:
	adrp x22, _ghczmprim_GHCziTypes_True_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_True_closure@pageoff
	add x22, x22, #2
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1fs_srt-(_Lc1ey_info)+0
_Lc1ey_info:
Lc1ey:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1fo
Lc1eO:
	adrp x22, _ghczmprim_GHCziTypes_True_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_True_closure@pageoff
	add x22, x22, #2
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
Lu1fo:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1eG
Lc1eK:
	ldr x15, [ x15, 6 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -8 ]
	str x17, [ x20 ]
	str x15, [ x20, 8 ]
	sub x20, x20, #8
	b _ghczmprim_GHCziClasses_zl_info
Lc1eG:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
	.quad	2
	.long	30
	.long	_Lu1fr_srt-(_Lc1eR_info)+0
_Lc1eR_info:
Lc1eR:
	ldr x17, [ x20, 16 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.ne Lc1eZ
Lc1f4:
	ldr x14, [ x15, 5 ]
	ldr x15, [ x15, 13 ]
	adrp x13, _Lc1f2_info@page
	add x13, x13, _Lc1f2_info@pageoff
	str x13, [ x20 ]
	adrp x23, _Lr18q_closure@page
	add x23, x23, _Lr18q_closure@pageoff
	adrp x13, _stg_ap_pp_info@page
	add x13, x13, _stg_ap_pp_info@pageoff
	str x13, [ x20, -24 ]
	str x17, [ x20, -16 ]
	str x14, [ x20, -8 ]
	str x15, [ x20, 16 ]
	sub x20, x20, #24
	b _ghczmprim_GHCziClasses_compare_info
Lc1eZ:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
	.quad	2
	.long	30
	.long	_Lu1fq_srt-(_Lc1f2_info)+0
_Lc1f2_info:
Lc1f2:
	mov x17, x22
	and x17, x17, #7
	mov w15, #3
	cmp x17, x15
	b.lo Lu1fp
Lc1fi:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
Lu1fp:
	mov w15, #2
	cmp x17, x15
	b.lo Lc1fa
Lc1fe:
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdDouble_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdDouble_closure@pageoff
	adrp x17, _stg_ap_pp_info@page
	add x17, x17, _stg_ap_pp_info@pageoff
	str x17, [ x20 ]
	b _ghczmprim_GHCziClasses_zl_info
Lc1fa:
	adrp x22, _ghczmprim_GHCziTypes_True_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_True_closure@pageoff
	add x22, x22, #2
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
.data
	.balign 8
_Lr18r_closure:
	.quad	_Lr18r_info
	.quad	_Lu1ft_srt
	.quad	0
.text
	.balign 8
	.quad	0
	.long	21
	.long	_Lu1dT_srt-(_Lr18s_info)+0
_Lr18s_info:
Lc1ge:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1gf
Lc1gg:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x17
	str x17, [ sp, 32 ]
	bl _newCAF
	mov x17, x0
	ldp x29, x30, [sp], #16
	cbz x17, Lc1gd
Lc1gc:
	adrp x15, _stg_bh_upd_frame_info@page
	add x15, x15, _stg_bh_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdChar_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdChar_closure@pageoff
	adrp x22, _ghczmprim_GHCziClasses_zdfOrdList_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_zdfOrdList_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1gd:
	ldr x17, [ sp, 16 ]
	ldr x17, [ x17 ]
	br x17
Lc1gf:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.data
	.balign 8
_Lr18s_closure:
	.quad	_Lr18s_info
	.quad	0
	.quad	0
	.quad	0
.data
	.balign 8
_Lu1hM_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lr18s_closure
	.quad	_Lu1fq_srt
	.quad	0
.data
	.balign 8
_Lu1hN_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lu1fs_srt
	.quad	_Lu1hM_srt
	.quad	0
.text
	.balign 8
	.quad	8589934607
	.quad	1
	.long	14
	.long	0
_Lr18t_info:
Lc1gA:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #48
	cmp x14, x28
	b.lo Lc1gB
Lc1gC:
	adrp x14, _Lc1gs_info@page
	add x14, x14, _Lc1gs_info@pageoff
	str x14, [ x20, -16 ]
	mov x22, x15
	str x17, [ x20, -8 ]
	sub x20, x20, #16
	and x17, x22, #7
	cbnz x17, Lc1gs
Lc1gt:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1hN_srt-(_Lc1gs_info)+0
_Lc1gs_info:
Lc1gs:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1hJ
Lc1gy:
	ldr x14, [ x15, 5 ]
	ldr x15, [ x15, 13 ]
	adrp x13, _Lc1hd_info@page
	add x13, x13, _Lc1hd_info@pageoff
	str x13, [ x20, -8 ]
	mov x22, x17
	str x15, [ x20 ]
	str x14, [ x20, 8 ]
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1hd
Lc1hf:
	ldr x17, [ x22 ]
	br x17
Lu1hJ:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1gw
Lc1gx:
	ldr x15, [ x15, 6 ]
	adrp x14, _Lc1gU_info@page
	add x14, x14, _Lc1gU_info@pageoff
	str x14, [ x20 ]
	mov x22, x17
	str x15, [ x20, 8 ]
	and x17, x22, #7
	cbnz x17, Lc1gU
Lc1gW:
	ldr x17, [ x22 ]
	br x17
Lc1gw:
	adrp x15, _Lc1gF_info@page
	add x15, x15, _Lc1gF_info@pageoff
	str x15, [ x20, 8 ]
	mov x22, x17
	add x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1gF
Lc1gH:
	ldr x17, [ x22 ]
	br x17
Lc1gB:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18t_closure@page
	add x22, x22, _Lr18t_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
	.quad	0
	.long	30
	.long	0
_Lc1gF_info:
Lc1gF:
	mov x17, x22
	and x17, x17, #7
	mov w15, #1
	cmp x17, x15
	b.ne Lc1gN
Lc1gR:
	adrp x22, _ghczmprim_GHCziTypes_EQ_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_EQ_closure@pageoff
	add x22, x22, #2
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
Lc1gN:
	adrp x22, _ghczmprim_GHCziTypes_LT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_LT_closure@pageoff
	add x22, x22, #1
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1fs_srt-(_Lc1gU_info)+0
_Lc1gU_info:
Lc1gU:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1hK
Lc1ha:
	adrp x22, _ghczmprim_GHCziTypes_LT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_LT_closure@pageoff
	add x22, x22, #1
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
Lu1hK:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1h2
Lc1h6:
	ldr x15, [ x15, 6 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -8 ]
	str x17, [ x20 ]
	str x15, [ x20, 8 ]
	sub x20, x20, #8
	b _ghczmprim_GHCziClasses_compare_info
Lc1h2:
	adrp x22, _ghczmprim_GHCziTypes_GT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_GT_closure@pageoff
	add x22, x22, #3
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
	.quad	2
	.long	30
	.long	_Lu1hM_srt-(_Lc1hd_info)+0
_Lc1hd_info:
Lc1hd:
	ldr x17, [ x20, 16 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.ne Lc1hl
Lc1hq:
	ldr x14, [ x15, 5 ]
	ldr x15, [ x15, 13 ]
	adrp x13, _Lc1ho_info@page
	add x13, x13, _Lc1ho_info@pageoff
	str x13, [ x20 ]
	adrp x23, _Lr18s_closure@page
	add x23, x23, _Lr18s_closure@pageoff
	adrp x13, _stg_ap_pp_info@page
	add x13, x13, _stg_ap_pp_info@pageoff
	str x13, [ x20, -24 ]
	str x17, [ x20, -16 ]
	str x14, [ x20, -8 ]
	str x15, [ x20, 16 ]
	sub x20, x20, #24
	b _ghczmprim_GHCziClasses_compare_info
Lc1hl:
	adrp x22, _ghczmprim_GHCziTypes_GT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_GT_closure@pageoff
	add x22, x22, #3
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
	.quad	2
	.long	30
	.long	_Lu1fq_srt-(_Lc1ho_info)+0
_Lc1ho_info:
Lc1ho:
	mov x17, x22
	and x17, x17, #7
	mov w15, #3
	cmp x17, x15
	b.lo Lu1hL
Lc1hE:
	adrp x22, _ghczmprim_GHCziTypes_GT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_GT_closure@pageoff
	add x22, x22, #3
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
Lu1hL:
	mov w15, #2
	cmp x17, x15
	b.lo Lc1hw
Lc1hA:
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdDouble_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdDouble_closure@pageoff
	adrp x17, _stg_ap_pp_info@page
	add x17, x17, _stg_ap_pp_info@pageoff
	str x17, [ x20 ]
	b _ghczmprim_GHCziClasses_compare_info
Lc1hw:
	adrp x22, _ghczmprim_GHCziTypes_LT_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_LT_closure@pageoff
	add x22, x22, #1
	add x20, x20, #24
	ldr x17, [ x20 ]
	br x17
.data
	.balign 8
_Lr18t_closure:
	.quad	_Lr18t_info
	.quad	_Lu1hN_srt
	.quad	0
.data
	.balign 8
_Lu1iz_srt:
	.quad	_stg_SRT_2_info
	.quad	_base_GHCziShow_zdfShowChar_closure
	.quad	_base_GHCziShow_zdfShowList_closure
	.quad	0
.text
	.balign 8
	.quad	0
	.long	21
	.long	_Lu1iz_srt-(_Lr18u_info)+0
_Lr18u_info:
Lc1iw:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ix
Lc1iy:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x17
	str x17, [ sp, 32 ]
	bl _newCAF
	mov x17, x0
	ldp x29, x30, [sp], #16
	cbz x17, Lc1iv
Lc1iu:
	adrp x15, _stg_bh_upd_frame_info@page
	add x15, x15, _stg_bh_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _base_GHCziShow_zdfShowChar_closure@page
	add x23, x23, _base_GHCziShow_zdfShowChar_closure@pageoff
	adrp x22, _base_GHCziShow_zdfShowList_closure@page
	add x22, x22, _base_GHCziShow_zdfShowList_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1iv:
	ldr x17, [ sp, 16 ]
	ldr x17, [ x17 ]
	br x17
Lc1ix:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.data
	.balign 8
_Lr18u_closure:
	.quad	_Lr18u_info
	.quad	0
	.quad	0
	.quad	0
.data
	.balign 8
_Lu1mi_srt:
	.quad	_stg_SRT_1_info
	.quad	_ghczmprim_GHCziCString_unpackCStringzh_closure
	.quad	0
.data
	.balign 8
_Lu1mj_srt:
	.quad	_stg_SRT_2_info
	.quad	_base_GHCziShow_showString_closure
	.quad	_Lu1mi_srt
	.quad	0
.data
	.balign 8
_Lu1mk_srt:
	.quad	_stg_SRT_1_info
	.quad	_base_GHCziFloat_zdfShowDouble_closure
	.quad	0
.data
	.balign 8
_Lu1ml_srt:
	.quad	_stg_SRT_3_info
	.quad	_base_GHCziBase_zi_closure
	.quad	_Lu1mj_srt
	.quad	_Lu1mk_srt
	.quad	0
.data
	.balign 8
_Lu1mm_srt:
	.quad	_stg_SRT_1_info
	.quad	_Lu1ml_srt
	.quad	0
.data
	.balign 8
_Lu1mn_srt:
	.quad	_stg_SRT_2_info
	.quad	_base_GHCziShow_showCommaSpace_closure
	.quad	_Lu1mm_srt
	.quad	0
.data
	.balign 8
_Lu1mo_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lr18u_closure
	.quad	_Lu1mn_srt
	.quad	0
.data
	.balign 8
_Lu1mp_srt:
	.quad	_stg_SRT_1_info
	.quad	_Lu1mo_srt
	.quad	0
.data
	.balign 8
_Lu1mq_srt:
	.quad	_stg_SRT_1_info
	.quad	_Lu1mp_srt
	.quad	0
.data
	.balign 8
_Lu1mr_srt:
	.quad	_stg_SRT_1_info
	.quad	_base_GHCziShow_zdfShowInt_closure
	.quad	0
.data
	.balign 8
_Lu1ms_srt:
	.quad	_stg_SRT_3_info
	.quad	_base_GHCziBase_zi_closure
	.quad	_Lu1mj_srt
	.quad	_Lu1mr_srt
	.quad	0
.data
	.balign 8
_Lu1mt_srt:
	.quad	_stg_SRT_4_info
	.quad	_base_GHCziShow_showParen_closure
	.quad	_Lu1fs_srt
	.quad	_Lu1mq_srt
	.quad	_Lu1ms_srt
	.quad	0
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1iV_str:
	.string "A"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1jk_str:
	.string "B "
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1kd_str:
	.string "}"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1kG_str:
	.string "val = "
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1lj_str:
	.string "name = "
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1lF_str:
	.string "C {"
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1c9_info)+0
_Ls1c9_info:
Lc1iW:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1iX
Lc1iY:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1iV_str@page
	add x23, x23, _c1iV_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1iX:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1mr_srt-(_Ls1cg_info)+0
_Ls1cg_info:
Lc1j9:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1ja
Lc1jb:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x23, _base_GHCziShow_zdfShowInt_closure@page
	add x23, x23, _base_GHCziShow_zdfShowInt_closure@pageoff
	adrp x15, _stg_ap_pp_info@page
	add x15, x15, _stg_ap_pp_info@pageoff
	str x15, [ x20, -40 ]
	adrp x15, _stg_INTLIKE_closure@page
	add x15, x15, _stg_INTLIKE_closure@pageoff
	add x15, x15, #433
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _base_GHCziShow_showsPrec_info
Lc1ja:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1cd_info)+0
_Ls1cd_info:
Lc1jl:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1jm
Lc1jn:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1jk_str@page
	add x23, x23, _c1jk_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1jm:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mj_srt-(_Ls1ce_info)+0
_Ls1ce_info:
Lc1jo:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1jp
Lc1jq:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1js
Lc1jr:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x17, _Ls1cd_info@page
	add x17, x17, _Ls1cd_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1js:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1jp:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1ms_srt-(_Ls1ch_info)+0
_Ls1ch_info:
Lc1jt:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ju
Lc1jv:
	add x21, x21, #40
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1jx
Lc1jw:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x15, _Ls1cg_info@page
	add x15, x15, _Ls1cg_info@pageoff
	str x15, [ x21, -32 ]
	str x17, [ x21, -16 ]
	sub x17, x21, #32
	adrp x15, _Ls1ce_info@page
	add x15, x15, _Ls1ce_info@pageoff
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1jx:
	mov w15, #40
	str x15, [ x19, 904 ]
Lc1ju:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1fs_srt-(_Ls1cc_info)+0
_Ls1cc_info:
Lc1jC:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1jD
Lc1jE:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@pageoff
	adrp x15, _stg_ap_pp_info@page
	add x15, x15, _stg_ap_pp_info@pageoff
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	adrp x17, _stg_INTLIKE_closure@page
	add x17, x17, _stg_INTLIKE_closure@pageoff
	add x17, x17, #433
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _ghczmprim_GHCziClasses_zgze_info
Lc1jD:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1cw_info)+0
_Ls1cw_info:
Lc1ke:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1kf
Lc1kg:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1kd_str@page
	add x23, x23, _c1kd_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1kf:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mj_srt-(_Ls1cx_info)+0
_Ls1cx_info:
Lc1kh:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ki
Lc1kj:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1kl
Lc1kk:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x17, _Ls1cw_info@page
	add x17, x17, _Ls1cw_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1kl:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1ki:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1mk_srt-(_Ls1cv_info)+0
_Ls1cv_info:
Lc1kq:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1kr
Lc1ks:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x23, _base_GHCziFloat_zdfShowDouble_closure@page
	add x23, x23, _base_GHCziFloat_zdfShowDouble_closure@pageoff
	adrp x15, _stg_ap_pp_info@page
	add x15, x15, _stg_ap_pp_info@pageoff
	str x15, [ x20, -40 ]
	adrp x15, _stg_INTLIKE_closure@page
	add x15, x15, _stg_INTLIKE_closure@pageoff
	add x15, x15, #257
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _base_GHCziShow_showsPrec_info
Lc1kr:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1ml_srt-(_Ls1cy_info)+0
_Ls1cy_info:
Lc1kt:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ku
Lc1kv:
	add x21, x21, #40
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1kx
Lc1kw:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x15, _Ls1cx_info@page
	add x15, x15, _Ls1cx_info@pageoff
	str x15, [ x21, -32 ]
	sub x15, x21, #32
	adrp x14, _Ls1cv_info@page
	add x14, x14, _Ls1cv_info@pageoff
	str x14, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x24, x15
	mov x23, x17
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1kx:
	mov w15, #40
	str x15, [ x19, 904 ]
Lc1ku:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1cs_info)+0
_Ls1cs_info:
Lc1kH:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1kI
Lc1kJ:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1kG_str@page
	add x23, x23, _c1kG_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1kI:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mj_srt-(_Ls1ct_info)+0
_Ls1ct_info:
Lc1kK:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1kL
Lc1kM:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1kO
Lc1kN:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x17, _Ls1cs_info@page
	add x17, x17, _Ls1cs_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1kO:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1kL:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1mm_srt-(_Ls1cz_info)+0
_Ls1cz_info:
Lc1kP:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1kQ
Lc1kR:
	add x21, x21, #40
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1kT
Lc1kS:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x15, _Ls1cy_info@page
	add x15, x15, _Ls1cy_info@pageoff
	str x15, [ x21, -32 ]
	str x17, [ x21, -16 ]
	sub x17, x21, #32
	adrp x15, _Ls1ct_info@page
	add x15, x15, _Ls1ct_info@pageoff
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1kT:
	mov w15, #40
	str x15, [ x19, 904 ]
Lc1kQ:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1mn_srt-(_Ls1cA_info)+0
_Ls1cA_info:
Lc1kU:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1kV
Lc1kW:
	add x21, x21, #24
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1kY
Lc1kX:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x15, _Ls1cz_info@page
	add x15, x15, _Ls1cz_info@pageoff
	str x15, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x24, x17
	adrp x23, _base_GHCziShow_showCommaSpace_closure@page
	add x23, x23, _base_GHCziShow_showCommaSpace_closure@pageoff
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1kY:
	mov w15, #24
	str x15, [ x19, 904 ]
Lc1kV:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lr18u_closure-(_Ls1cr_info)+0
_Ls1cr_info:
Lc1l3:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1l4
Lc1l5:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x23, _Lr18u_closure@page
	add x23, x23, _Lr18u_closure@pageoff
	adrp x15, _stg_ap_pp_info@page
	add x15, x15, _stg_ap_pp_info@pageoff
	str x15, [ x20, -40 ]
	adrp x15, _stg_INTLIKE_closure@page
	add x15, x15, _stg_INTLIKE_closure@pageoff
	add x15, x15, #257
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _base_GHCziShow_showsPrec_info
Lc1l4:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lu1mo_srt-(_Ls1cB_info)+0
_Ls1cB_info:
Lc1l6:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1l7
Lc1l8:
	add x21, x21, #48
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1la
Lc1l9:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x14, _Ls1cA_info@page
	add x14, x14, _Ls1cA_info@pageoff
	str x14, [ x21, -40 ]
	str x15, [ x21, -24 ]
	sub x15, x21, #40
	adrp x14, _Ls1cr_info@page
	add x14, x14, _Ls1cr_info@pageoff
	str x14, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	mov x24, x15
	mov x23, x17
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1la:
	mov w15, #48
	str x15, [ x19, 904 ]
Lc1l7:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1co_info)+0
_Ls1co_info:
Lc1lk:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ll
Lc1lm:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1lj_str@page
	add x23, x23, _c1lj_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1ll:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mj_srt-(_Ls1cp_info)+0
_Ls1cp_info:
Lc1ln:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1lo
Lc1lp:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1lr
Lc1lq:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x17, _Ls1co_info@page
	add x17, x17, _Ls1co_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1lr:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1lo:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lu1mp_srt-(_Ls1cC_info)+0
_Ls1cC_info:
Lc1ls:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1lt
Lc1lu:
	add x21, x21, #48
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1lw
Lc1lv:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x14, _Ls1cB_info@page
	add x14, x14, _Ls1cB_info@pageoff
	str x14, [ x21, -40 ]
	str x15, [ x21, -24 ]
	str x17, [ x21, -16 ]
	sub x17, x21, #40
	adrp x15, _Ls1cp_info@page
	add x15, x15, _Ls1cp_info@pageoff
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1lw:
	mov w15, #48
	str x15, [ x19, 904 ]
Lc1lt:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mi_srt-(_Ls1cm_info)+0
_Ls1cm_info:
Lc1lG:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1lH
Lc1lI:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1lF_str@page
	add x23, x23, _c1lF_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringzh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1lH:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1mj_srt-(_Ls1cn_info)+0
_Ls1cn_info:
Lc1lJ:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1lK
Lc1lL:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1lN
Lc1lM:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x17, _Ls1cm_info@page
	add x17, x17, _Ls1cm_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1lN:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1lK:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lu1mq_srt-(_Ls1cD_info)+0
_Ls1cD_info:
Lc1lO:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1lP
Lc1lQ:
	add x21, x21, #48
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1lS
Lc1lR:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x14, _Ls1cC_info@page
	add x14, x14, _Ls1cC_info@pageoff
	str x14, [ x21, -40 ]
	str x15, [ x21, -24 ]
	str x17, [ x21, -16 ]
	sub x17, x21, #40
	adrp x15, _Ls1cn_info@page
	add x15, x15, _Ls1cn_info@pageoff
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziBase_zi_closure@page
	add x22, x22, _base_GHCziBase_zi_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_pp_fast
Lc1lS:
	mov w15, #48
	str x15, [ x19, 904 ]
Lc1lP:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1fs_srt-(_Ls1cl_info)+0
_Ls1cl_info:
Lc1lX:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1lY
Lc1lZ:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfOrdInt_closure@pageoff
	adrp x15, _stg_ap_pp_info@page
	add x15, x15, _stg_ap_pp_info@pageoff
	str x15, [ x20, -40 ]
	str x17, [ x20, -32 ]
	adrp x17, _stg_INTLIKE_closure@page
	add x17, x17, _stg_INTLIKE_closure@pageoff
	add x17, x17, #433
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _ghczmprim_GHCziClasses_zgze_info
Lc1lY:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	1
	.long	14
	.long	0
_Lr18v_info:
Lc1m5:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #16
	cmp x14, x28
	b.lo Lc1m6
Lc1m7:
	adrp x14, _Lc1iM_info@page
	add x14, x14, _Lc1iM_info@pageoff
	str x14, [ x20, -16 ]
	mov x22, x17
	str x15, [ x20, -8 ]
	sub x20, x20, #16
	and x17, x22, #7
	cbnz x17, Lc1iM
Lc1iN:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1mt_srt-(_Lc1iM_info)+0
_Lc1iM_info:
Lc1iM:
	ldr x15, [ x20, 8 ]
	mov x17, x22
	and x14, x17, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1mh
Lc1m3:
	add x21, x21, #56
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1mg
Lc1mf:
	ldr x14, [ x17, 5 ]
	ldr x17, [ x17, 13 ]
	adrp x13, _Ls1cD_info@page
	add x13, x13, _Ls1cD_info@pageoff
	str x13, [ x21, -48 ]
	str x17, [ x21, -32 ]
	str x14, [ x21, -24 ]
	sub x17, x21, #48
	adrp x14, _Ls1cl_info@page
	add x14, x14, _Ls1cl_info@pageoff
	str x14, [ x21, -16 ]
	str x15, [ x21 ]
	sub x15, x21, #16
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziShow_showParen_closure@page
	add x22, x22, _base_GHCziShow_showParen_closure@pageoff
	add x20, x20, #16
	b _stg_ap_pp_fast
Lu1mh:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1m1
Lc1m2:
	add x21, x21, #48
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1md
Lc1mc:
	ldr x17, [ x17, 6 ]
	adrp x14, _Ls1ch_info@page
	add x14, x14, _Ls1ch_info@pageoff
	str x14, [ x21, -40 ]
	str x17, [ x21, -24 ]
	sub x17, x21, #40
	adrp x14, _Ls1cc_info@page
	add x14, x14, _Ls1cc_info@pageoff
	str x14, [ x21, -16 ]
	str x15, [ x21 ]
	sub x15, x21, #16
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziShow_showParen_closure@page
	add x22, x22, _base_GHCziShow_showParen_closure@pageoff
	add x20, x20, #16
	b _stg_ap_pp_fast
Lc1m1:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1ma
Lc1m9:
	adrp x17, _Ls1c9_info@page
	add x17, x17, _Ls1c9_info@pageoff
	str x17, [ x21, -8 ]
	sub x17, x21, #8
	mov x23, x17
	adrp x22, _base_GHCziShow_showString_closure@page
	add x22, x22, _base_GHCziShow_showString_closure@pageoff
	add x20, x20, #16
	b _stg_ap_p_fast
Lc1m6:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18v_closure@page
	add x22, x22, _Lr18v_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
Lc1ma:
	mov w15, #16
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
Lc1md:
	mov w15, #48
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
Lc1mg:
	mov w15, #56
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
.data
	.balign 8
_Lr18v_closure:
	.quad	_Lr18v_info
	.quad	_Lu1mt_srt
	.quad	0
.text
	.balign 8
	.quad	4294967301
	.quad	1
	.long	9
	.long	_Lr18v_closure-(_Ls1cH_info)+0
_Ls1cH_info:
Lc1pX:
	mov x17, x23
	mov x15, x22
Lc1pZ:
	ldr x15, [ x15, 7 ]
	mov x24, x17
	mov x23, x15
	b _Lr18v_info
.text
	.balign 8
	.quad	8589934607
	.quad	2
	.long	14
	.long	0
_Lr18w_info:
Lc1q0:
	mov x17, x24
	mov x15, x23
Lc1q2:
	add x21, x21, #16
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1q4
Lc1q3:
	adrp x14, _Ls1cH_info@page
	add x14, x14, _Ls1cH_info@pageoff
	str x14, [ x21, -8 ]
	adrp x14, _stg_INTLIKE_closure@page
	add x14, x14, _stg_INTLIKE_closure@pageoff
	add x14, x14, #257
	str x14, [ x21 ]
	sub x14, x21, #7
	mov x25, x17
	mov x24, x15
	mov x23, x14
	adrp x22, _base_GHCziShow_showListzuzu_closure@page
	add x22, x22, _base_GHCziShow_showListzuzu_closure@pageoff
	b _stg_ap_ppp_fast
Lc1q4:
	mov w14, #16
	str x14, [ x19, 904 ]
Lc1q1:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18w_closure@page
	add x22, x22, _Lr18w_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18w_closure:
	.quad	_Lr18w_info
	.quad	_base_GHCziShow_showListzuzu_closure
	.quad	_Lr18v_closure
	.quad	0
.text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	_Lr18v_closure-(_Lr18x_info)+0
_Lr18x_info:
Lc1qj:
	mov x17, x23
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1qk
Lc1ql:
	mov x24, x17
	adrp x23, _stg_INTLIKE_closure@page
	add x23, x23, _stg_INTLIKE_closure@pageoff
	add x23, x23, #257
	adrp x17, _stg_ap_p_info@page
	add x17, x17, _stg_ap_p_info@pageoff
	str x17, [ x20, -16 ]
	adrp x17, _ghczmprim_GHCziTypes_ZMZN_closure@page
	add x17, x17, _ghczmprim_GHCziTypes_ZMZN_closure@pageoff
	add x17, x17, #1
	str x17, [ x20, -8 ]
	sub x20, x20, #16
	b _Lr18v_info
Lc1qk:
	mov x23, x17
	adrp x22, _Lr18x_closure@page
	add x22, x22, _Lr18x_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18x_closure:
	.quad	_Lr18x_info
	.quad	0
.data
	.balign 8
	.globl _A_zdfShowT_closure
_A_zdfShowT_closure:
	.quad	_base_GHCziShow_CZCShow_con_info
	.quad	_Lr18v_closure+2
	.quad	_Lr18x_closure+1
	.quad	_Lr18w_closure+2
	.quad	0
.data
	.balign 8
_Lu1qD_srt:
	.quad	_stg_SRT_2_info
	.quad	_ghczmprim_GHCziClasses_zdfEqChar_closure
	.quad	_ghczmprim_GHCziClasses_zdfEqList_closure
	.quad	0
.text
	.balign 8
	.quad	0
	.long	21
	.long	_Lu1qD_srt-(_Lr18y_info)+0
_Lr18y_info:
Lc1qA:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1qB
Lc1qC:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	mov x0, x19
	mov x1, x17
	str x17, [ sp, 32 ]
	bl _newCAF
	mov x17, x0
	ldp x29, x30, [sp], #16
	cbz x17, Lc1qz
Lc1qy:
	adrp x15, _stg_bh_upd_frame_info@page
	add x15, x15, _stg_bh_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfEqChar_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfEqChar_closure@pageoff
	adrp x22, _ghczmprim_GHCziClasses_zdfEqList_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_zdfEqList_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_p_fast
Lc1qz:
	ldr x17, [ sp, 16 ]
	ldr x17, [ x17 ]
	br x17
Lc1qB:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.data
	.balign 8
_Lr18y_closure:
	.quad	_Lr18y_info
	.quad	0
	.quad	0
	.quad	0
.data
	.balign 8
_Lu1sB_srt:
	.quad	_stg_SRT_2_info
	.quad	_base_ControlziExceptionziBase_patError_closure
	.quad	_ghczmprim_GHCziClasses_zdfEqInt_closure
	.quad	0
.data
	.balign 8
_Lu1sC_srt:
	.quad	_stg_SRT_1_info
	.quad	_ghczmprim_GHCziClasses_zdfEqDouble_closure
	.quad	0
.data
	.balign 8
_Lu1sD_srt:
	.quad	_stg_SRT_4_info
	.quad	_base_ControlziExceptionziBase_patError_closure
	.quad	_ghczmprim_GHCziClasses_zaza_closure
	.quad	_Lr18y_closure
	.quad	_Lu1sC_srt
	.quad	0
.data
	.balign 8
_Lu1sE_srt:
	.quad	_stg_SRT_2_info
	.quad	_Lu1sB_srt
	.quad	_Lu1sD_srt
	.quad	0
.data
	.balign 8
_Lu1sF_srt:
	.quad	_stg_SRT_1_info
	.quad	_Lu1sE_srt
	.quad	0
.data
	.balign 8
_Lu1sG_srt:
	.quad	_stg_SRT_1_info
	.quad	_Lu1sF_srt
	.quad	0
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1rA_str:
	.string "A.hs:4:13-14|case"
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1rI_str:
	.string "A.hs:4:13-14|case"
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lu1sC_srt-(_Ls1cZ_info)+0
_Ls1cZ_info:
Lc1rP:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1rQ
Lc1rR:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfEqDouble_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfEqDouble_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -40 ]
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _ghczmprim_GHCziClasses_zeze_info
Lc1rQ:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lr18y_closure-(_Ls1cY_info)+0
_Ls1cY_info:
Lc1rW:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1rX
Lc1rY:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x23, _Lr18y_closure@page
	add x23, x23, _Lr18y_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -40 ]
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _ghczmprim_GHCziClasses_zeze_info
Lc1rX:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	1
	.long	14
	.long	0
_Lr18z_info:
Lc1rZ:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #32
	cmp x14, x28
	b.lo Lc1s0
Lc1s1:
	and x14, x15, #7
	cbz x14, Lc1r0
Lc1qZ:
	mov w13, #7
	cmp x14, x13
	b.eq Lc1qU
Lc1qT:
	sub x14, x14, #1
Lu1sy:
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	sub x20, x20, #24
Lc1qY:
	and x13, x17, #7
	cbz x13, Lc1rg
Lc1rf:
	mov w12, #7
	cmp x13, x12
	b.eq Lc1ra
Lc1r9:
	sub x17, x13, #1
Lu1sA:
	str x14, [ x20 ]
	sub x20, x20, #8
Lc1re:
	cmp x14, x17
	cset x17, ne
	mov w14, #1
	cmp x17, x14
	b.ne Lc1s5
Lc1ss:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #32
	ldr x17, [ x20 ]
	br x17
Lc1qU:
	mov x14, #65528
	movk x14, #65535, lsl #16
	movk x14, #65535, lsl #32
	movk x14, #65535, lsl #48
	and x14, x15, x14
	ldr x14, [ x14 ]
	ldr w14, [ x14, -4 ]
	ubfm x14, x14, #0, #31
Lu1sx:
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	sub x20, x20, #24
	b Lc1qY
Lc1r0:
	adrp x14, _Lc1qW_info@page
	add x14, x14, _Lc1qW_info@pageoff
	str x14, [ x20, -24 ]
	mov x22, x15
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	sub x20, x20, #24
	and x17, x22, #7
	cbnz x17, Lc1qW
Lc1qX:
	ldr x17, [ x22 ]
	br x17
	.quad	2
	.long	30
	.long	_Lu1sG_srt-(_Lc1qW_info)+0
_Lc1qW_info:
Lc1qW:
	ldr x15, [ x20, 8 ]
	ldr x17, [ x20, 16 ]
	mov x14, x22
	mov x13, #65528
	movk x13, #65535, lsl #16
	movk x13, #65535, lsl #32
	movk x13, #65535, lsl #48
	and x14, x14, x13
	ldr x14, [ x14 ]
	ldr w14, [ x14, -4 ]
	ubfm x14, x14, #0, #31
	b Lc1qY
Lc1ra:
	mov x13, #65528
	movk x13, #65535, lsl #16
	movk x13, #65535, lsl #32
	movk x13, #65535, lsl #48
	and x17, x17, x13
	ldr x17, [ x17 ]
	ldr w17, [ x17, -4 ]
	ubfm x17, x17, #0, #31
Lu1sz:
	str x14, [ x20 ]
	sub x20, x20, #8
	b Lc1re
Lc1rg:
	adrp x15, _Lc1rc_info@page
	add x15, x15, _Lc1rc_info@pageoff
	str x15, [ x20, -8 ]
	mov x22, x17
	str x14, [ x20 ]
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1rc
Lc1rd:
	ldr x17, [ x22 ]
	br x17
	.quad	67
	.long	30
	.long	_Lu1sF_srt-(_Lc1rc_info)+0
_Lc1rc_info:
Lc1rc:
	ldr x15, [ x20, 16 ]
	ldr x14, [ x20, 8 ]
	mov x17, x22
	mov x13, #65528
	movk x13, #65535, lsl #16
	movk x13, #65535, lsl #32
	movk x13, #65535, lsl #48
	and x17, x17, x13
	ldr x17, [ x17 ]
	ldr w17, [ x17, -4 ]
	ubfm x17, x17, #0, #31
	b Lc1re
Lc1s5:
	adrp x17, _Lc1rp_info@page
	add x17, x17, _Lc1rp_info@pageoff
	str x17, [ x20, 16 ]
	mov x22, x15
	add x20, x20, #16
	and x17, x22, #7
	cbnz x17, Lc1rp
Lc1rq:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1sE_srt-(_Lc1rp_info)+0
_Lc1rp_info:
Lc1rp:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1sw
Lc1sk:
	ldr x14, [ x15, 5 ]
	ldr x15, [ x15, 13 ]
	adrp x13, _Lc1rD_info@page
	add x13, x13, _Lc1rD_info@pageoff
	str x13, [ x20, -8 ]
	mov x22, x17
	str x15, [ x20 ]
	str x14, [ x20, 8 ]
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1rD
Lc1rE:
	ldr x17, [ x22 ]
	br x17
Lu1sw:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1s9
Lc1sb:
	ldr x15, [ x15, 6 ]
	adrp x14, _Lc1rv_info@page
	add x14, x14, _Lc1rv_info@pageoff
	str x14, [ x20 ]
	mov x22, x17
	str x15, [ x20, 8 ]
	and x17, x22, #7
	cbnz x17, Lc1rv
Lc1rw:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1sB_srt-(_Lc1rv_info)+0
_Lc1rv_info:
Lc1rv:
	ldr x17, [ x20, 8 ]
	mov x15, x22
	and x14, x15, #7
	mov w13, #2
	cmp x14, x13
	b.ne Lc1se
Lc1si:
	ldr x15, [ x15, 6 ]
	adrp x23, _ghczmprim_GHCziClasses_zdfEqInt_closure@page
	add x23, x23, _ghczmprim_GHCziClasses_zdfEqInt_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -8 ]
	str x17, [ x20 ]
	str x15, [ x20, 8 ]
	sub x20, x20, #8
	b _ghczmprim_GHCziClasses_zeze_info
	.quad	2
	.long	30
	.long	_Lu1sD_srt-(_Lc1rD_info)+0
_Lc1rD_info:
Lc1rD:
	ldr x17, [ x20, 16 ]
	ldr x15, [ x20, 8 ]
	mov x14, x22
	and x13, x14, #7
	mov w12, #3
	cmp x13, x12
	b.ne Lc1sn
Lc1so:
	add x21, x21, #64
	ldr x13, [ x19, 856 ]
	cmp x21, x13
	b.hi Lc1sr
Lc1sq:
	ldr x13, [ x14, 5 ]
	ldr x14, [ x14, 13 ]
	adrp x12, _Ls1cZ_info@page
	add x12, x12, _Ls1cZ_info@pageoff
	str x12, [ x21, -56 ]
	str x15, [ x21, -40 ]
	str x14, [ x21, -32 ]
	sub x15, x21, #56
	adrp x14, _Ls1cY_info@page
	add x14, x14, _Ls1cY_info@pageoff
	str x14, [ x21, -24 ]
	str x17, [ x21, -8 ]
	str x13, [ x21 ]
	sub x17, x21, #24
	mov x24, x15
	mov x23, x17
	adrp x22, _ghczmprim_GHCziClasses_zaza_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_zaza_closure@pageoff
	add x20, x20, #24
	b _stg_ap_pp_fast
Lc1s0:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18z_closure@page
	add x22, x22, _Lr18z_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
Lc1s9:
	adrp x22, _ghczmprim_GHCziTypes_True_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_True_closure@pageoff
	add x22, x22, #2
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
Lc1se:
	adrp x23, _c1rA_str@page
	add x23, x23, _c1rA_str@pageoff
	add x20, x20, #16
	b _base_ControlziExceptionziBase_patError_info
Lc1sn:
	adrp x23, _c1rI_str@page
	add x23, x23, _c1rI_str@pageoff
	add x20, x20, #24
	b _base_ControlziExceptionziBase_patError_info
Lc1sr:
	mov w17, #64
	str x17, [ x19, 904 ]
	mov x22, x14
	b _stg_gc_unpt_r1
.data
	.balign 8
_Lr18z_closure:
	.quad	_Lr18z_info
	.quad	_Lu1sG_srt
	.quad	0
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	_Lr18z_closure-(_Lr18A_info)+0
_Lr18A_info:
Lc1tZ:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #8
	cmp x14, x28
	b.lo Lc1u0
Lc1u1:
	adrp x14, _Lc1tT_info@page
	add x14, x14, _Lc1tT_info@pageoff
	str x14, [ x20, -8 ]
	mov x24, x17
	mov x23, x15
	sub x20, x20, #8
	b _Lr18z_info
	.quad	0
	.long	30
	.long	0
_Lc1tT_info:
Lc1tT:
	mov x17, x22
	and x17, x17, #7
	mov w15, #1
	cmp x17, x15
	b.ne Lc1tX
Lc1tW:
	adrp x22, _ghczmprim_GHCziTypes_True_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_True_closure@pageoff
	add x22, x22, #2
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
Lc1tX:
	adrp x22, _ghczmprim_GHCziTypes_False_closure@page
	add x22, x22, _ghczmprim_GHCziTypes_False_closure@pageoff
	add x22, x22, #1
	add x20, x20, #8
	ldr x17, [ x20 ]
	br x17
Lc1u0:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18A_closure@page
	add x22, x22, _Lr18A_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18A_closure:
	.quad	_Lr18A_info
	.quad	0
.data
	.balign 8
	.globl _A_zdfEqT_closure
_A_zdfEqT_closure:
	.quad	_ghczmprim_GHCziClasses_CZCEq_con_info
	.quad	_Lr18z_closure+2
	.quad	_Lr18A_closure+2
	.quad	0
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lr18r_closure-(_Ls1d5_info)+0
_Ls1d5_info:
Lc1uq:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1ur
Lc1us:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	mov x24, x17
	mov x23, x15
	sub x20, x20, #16
	b _Lr18r_info
Lc1ur:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	2
	.long	14
	.long	0
_Lr18B_info:
Lc1ut:
	mov x17, x24
	mov x15, x23
Lc1uv:
	add x21, x21, #32
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1ux
Lc1uw:
	adrp x14, _Ls1d5_info@page
	add x14, x14, _Ls1d5_info@pageoff
	str x14, [ x21, -24 ]
	str x17, [ x21, -8 ]
	str x15, [ x21 ]
	sub x17, x21, #24
	mov x23, x17
	adrp x22, _ghczmprim_GHCziClasses_not_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_not_closure@pageoff
	b _stg_ap_p_fast
Lc1ux:
	mov w14, #32
	str x14, [ x19, 904 ]
Lc1uu:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18B_closure@page
	add x22, x22, _Lr18B_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18B_closure:
	.quad	_Lr18B_info
	.quad	_ghczmprim_GHCziClasses_not_closure
	.quad	_Lr18r_closure
	.quad	0
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lr18r_closure-(_Ls1d8_info)+0
_Ls1d8_info:
Lc1uS:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1uT
Lc1uU:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	mov x24, x17
	mov x23, x15
	sub x20, x20, #16
	b _Lr18r_info
Lc1uT:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	_Lr18B_closure-(_Lr18C_info)+0
_Lr18C_info:
Lc1v1:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #24
	cmp x14, x28
	b.lo Lc1v2
Lc1v3:
	add x21, x21, #32
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1v5
Lc1v4:
	adrp x14, _Ls1d8_info@page
	add x14, x14, _Ls1d8_info@pageoff
	str x14, [ x21, -24 ]
	str x17, [ x21, -8 ]
	str x15, [ x21 ]
	sub x14, x21, #24
	adrp x13, _Lc1uV_info@page
	add x13, x13, _Lc1uV_info@pageoff
	str x13, [ x20, -24 ]
	mov x23, x14
	adrp x22, _ghczmprim_GHCziClasses_not_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_not_closure@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	sub x20, x20, #24
	b _stg_ap_p_fast
	.quad	2
	.long	30
	.long	0
_Lc1uV_info:
Lc1uV:
	ldr x15, [ x20, 8 ]
	ldr x17, [ x20, 16 ]
	mov x14, x22
	and x14, x14, #7
	mov w13, #1
	cmp x14, x13
	b.ne Lc1uZ
Lc1uY:
	mov x17, #65528
	movk x17, #65535, lsl #16
	movk x17, #65535, lsl #32
	movk x17, #65535, lsl #48
	and x22, x15, x17
	add x20, x20, #24
	ldr x17, [ x22 ]
	br x17
Lc1uZ:
	mov x15, #65528
	movk x15, #65535, lsl #16
	movk x15, #65535, lsl #32
	movk x15, #65535, lsl #48
	and x22, x17, x15
	add x20, x20, #24
	ldr x17, [ x22 ]
	br x17
Lc1v5:
	mov w14, #32
	str x14, [ x19, 904 ]
Lc1v2:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18C_closure@page
	add x22, x22, _Lr18C_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18C_closure:
	.quad	_Lr18C_info
	.quad	0
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lr18r_closure-(_Ls1dc_info)+0
_Ls1dc_info:
Lc1vD:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1vE
Lc1vF:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	mov x24, x17
	mov x23, x15
	sub x20, x20, #16
	b _Lr18r_info
Lc1vE:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	_Lr18B_closure-(_Lr18D_info)+0
_Lr18D_info:
Lc1vG:
	mov x17, x24
	mov x15, x23
Lc1vI:
	add x21, x21, #32
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1vK
Lc1vJ:
	adrp x14, _Ls1dc_info@page
	add x14, x14, _Ls1dc_info@pageoff
	str x14, [ x21, -24 ]
	str x15, [ x21, -8 ]
	str x17, [ x21 ]
	sub x17, x21, #24
	mov x23, x17
	adrp x22, _ghczmprim_GHCziClasses_not_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_not_closure@pageoff
	b _stg_ap_p_fast
Lc1vK:
	mov w14, #32
	str x14, [ x19, 904 ]
Lc1vH:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18D_closure@page
	add x22, x22, _Lr18D_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18D_closure:
	.quad	_Lr18D_info
	.quad	0
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	_Lr18r_closure-(_Lr18E_info)+0
_Lr18E_info:
Lc1w1:
	mov x17, x24
	mov x15, x23
Lc1w3:
	mov x24, x15
	mov x23, x17
	b _Lr18r_info
.data
	.balign 8
_Lr18E_closure:
	.quad	_Lr18E_info
	.quad	0
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lr18r_closure-(_Ls1dh_info)+0
_Ls1dh_info:
Lc1wf:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1wg
Lc1wh:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	mov x24, x17
	mov x23, x15
	sub x20, x20, #16
	b _Lr18r_info
Lc1wg:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	_Lr18B_closure-(_Lr18F_info)+0
_Lr18F_info:
Lc1wo:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #24
	cmp x14, x28
	b.lo Lc1wp
Lc1wq:
	add x21, x21, #32
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1ws
Lc1wr:
	adrp x14, _Ls1dh_info@page
	add x14, x14, _Ls1dh_info@pageoff
	str x14, [ x21, -24 ]
	str x17, [ x21, -8 ]
	str x15, [ x21 ]
	sub x14, x21, #24
	adrp x13, _Lc1wi_info@page
	add x13, x13, _Lc1wi_info@pageoff
	str x13, [ x20, -24 ]
	mov x23, x14
	adrp x22, _ghczmprim_GHCziClasses_not_closure@page
	add x22, x22, _ghczmprim_GHCziClasses_not_closure@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	sub x20, x20, #24
	b _stg_ap_p_fast
	.quad	2
	.long	30
	.long	0
_Lc1wi_info:
Lc1wi:
	ldr x15, [ x20, 8 ]
	ldr x17, [ x20, 16 ]
	mov x14, x22
	and x14, x14, #7
	mov w13, #1
	cmp x14, x13
	b.ne Lc1wm
Lc1wl:
	mov x15, #65528
	movk x15, #65535, lsl #16
	movk x15, #65535, lsl #32
	movk x15, #65535, lsl #48
	and x22, x17, x15
	add x20, x20, #24
	ldr x17, [ x22 ]
	br x17
Lc1wm:
	mov x17, #65528
	movk x17, #65535, lsl #16
	movk x17, #65535, lsl #32
	movk x17, #65535, lsl #48
	and x22, x15, x17
	add x20, x20, #24
	ldr x17, [ x22 ]
	br x17
Lc1ws:
	mov w14, #32
	str x14, [ x19, 904 ]
Lc1wp:
	mov x24, x17
	mov x23, x15
	adrp x22, _Lr18F_closure@page
	add x22, x22, _Lr18F_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
_Lr18F_closure:
	.quad	_Lr18F_info
	.quad	0
.data
	.balign 8
	.globl _A_zdfOrdT_closure
_A_zdfOrdT_closure:
	.quad	_ghczmprim_GHCziClasses_CZCOrd_con_info
	.quad	_A_zdfEqT_closure+1
	.quad	_Lr18t_closure+2
	.quad	_Lr18r_closure+2
	.quad	_Lr18B_closure+2
	.quad	_Lr18E_closure+2
	.quad	_Lr18D_closure+2
	.quad	_Lr18C_closure+2
	.quad	_Lr18F_closure+2
	.quad	0
.data
	.balign 8
_Lu1xe_srt:
	.quad	_stg_SRT_1_info
	.quad	_base_ControlziExceptionziBase_recSelError_closure
	.quad	0
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1x2_str:
	.string "val"
.text
	.balign 8
	.quad	4294967301
	.quad	1
	.long	14
	.long	0
	.globl _A_zdfldZCAZCval_info
_A_zdfldZCAZCval_info:
Lc1x7:
	mov x17, x23
	sub x15, x20, #8
	cmp x15, x28
	b.lo Lc1x8
Lc1x9:
	adrp x15, _Lc1wX_info@page
	add x15, x15, _Lc1wX_info@pageoff
	str x15, [ x20, -8 ]
	mov x22, x17
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1wX
Lc1wY:
	ldr x17, [ x22 ]
	br x17
	.quad	0
	.long	30
	.long	_Lu1xe_srt-(_Lc1wX_info)+0
_Lc1wX_info:
Lc1wX:
	mov x17, x22
	and x15, x17, #7
	mov w14, #3
	cmp x15, x14
	b.ne Lc1x4
Lc1x5:
	ldr x17, [ x17, 13 ]
	mov x15, #65528
	movk x15, #65535, lsl #16
	movk x15, #65535, lsl #32
	movk x15, #65535, lsl #48
	and x22, x17, x15
	add x20, x20, #8
	ldr x17, [ x22 ]
	br x17
Lc1x4:
	adrp x23, _c1x2_str@page
	add x23, x23, _c1x2_str@pageoff
	add x20, x20, #8
	b _base_ControlziExceptionziBase_recSelError_info
Lc1x8:
	mov x23, x17
	adrp x22, _A_zdfldZCAZCval_closure@page
	add x22, x22, _A_zdfldZCAZCval_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
	.globl _A_zdfldZCAZCval_closure
_A_zdfldZCAZCval_closure:
	.quad	_A_zdfldZCAZCval_info
	.quad	_Lu1xe_srt
	.quad	0
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1xB_str:
	.string "name"
.text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	_A_zdfldZCAZCval_closure-(_A_zdfldZCAZCname_info)+0
	.globl _A_zdfldZCAZCname_info
_A_zdfldZCAZCname_info:
Lc1xG:
	mov x17, x23
	sub x15, x20, #8
	cmp x15, x28
	b.lo Lc1xH
Lc1xI:
	adrp x15, _Lc1xw_info@page
	add x15, x15, _Lc1xw_info@pageoff
	str x15, [ x20, -8 ]
	mov x22, x17
	sub x20, x20, #8
	and x17, x22, #7
	cbnz x17, Lc1xw
Lc1xx:
	ldr x17, [ x22 ]
	br x17
	.quad	0
	.long	30
	.long	_Lu1xe_srt-(_Lc1xw_info)+0
_Lc1xw_info:
Lc1xw:
	mov x17, x22
	and x15, x17, #7
	mov w14, #3
	cmp x15, x14
	b.ne Lc1xD
Lc1xE:
	ldr x17, [ x17, 5 ]
	mov x15, #65528
	movk x15, #65535, lsl #16
	movk x15, #65535, lsl #32
	movk x15, #65535, lsl #48
	and x22, x17, x15
	add x20, x20, #8
	ldr x17, [ x22 ]
	br x17
Lc1xD:
	adrp x23, _c1xB_str@page
	add x23, x23, _c1xB_str@pageoff
	add x20, x20, #8
	b _base_ControlziExceptionziBase_recSelError_info
Lc1xH:
	mov x23, x17
	adrp x22, _A_zdfldZCAZCname_closure@page
	add x22, x22, _A_zdfldZCAZCname_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
	.globl _A_zdfldZCAZCname_closure
_A_zdfldZCAZCname_closure:
	.quad	_A_zdfldZCAZCname_info
	.quad	0
.data
	.balign 8
_Lu1yg_srt:
	.quad	_stg_SRT_1_info
	.quad	_ghczmprim_GHCziCString_unpackCStringUtf8zh_closure
	.quad	0
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_c1y7_str:
	.string "hello \"world\"\n\323\222"
.text
	.balign 8
	.quad	0
	.long	15
	.long	_Lu1yg_srt-(_Ls1ds_info)+0
_Ls1ds_info:
Lc1y8:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1y9
Lc1ya:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	adrp x23, _c1y7_str@page
	add x23, x23, _c1y7_str@pageoff
	adrp x22, _ghczmprim_GHCziCString_unpackCStringUtf8zh_closure@page
	add x22, x22, _ghczmprim_GHCziCString_unpackCStringUtf8zh_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_n_fast
Lc1y9:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	4294967301
	.quad	2
	.long	14
	.long	0
	.globl _A_g_info
_A_g_info:
Lc1yb:
	mov x17, x23
Lc1yd:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1yf
Lc1ye:
	adrp x15, _Ls1ds_info@page
	add x15, x15, _Ls1ds_info@pageoff
	str x15, [ x21, -8 ]
	sub x15, x21, #8
	mov x24, x17
	mov x23, x15
	adrp x22, _base_GHCziBase_zpzp_closure@page
	add x22, x22, _base_GHCziBase_zpzp_closure@pageoff
	b _stg_ap_pp_fast
Lc1yf:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1yc:
	mov x23, x17
	adrp x22, _A_g_closure@page
	add x22, x22, _A_g_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
	.globl _A_g_closure
_A_g_closure:
	.quad	_A_g_info
	.quad	_base_GHCziBase_zpzp_closure
	.quad	_Lu1yg_srt
	.quad	0
.data
	.balign 8
_Lr18H_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18G_bytes
.data
	.balign 8
_Lr18J_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18I_bytes
.data
	.balign 8
	.globl _A_zdtrModule_closure
_A_zdtrModule_closure:
	.quad	_ghczmprim_GHCziTypes_Module_con_info
	.quad	_Lr18H_closure+1
	.quad	_Lr18J_closure+1
	.quad	3
.data
	.balign 8
_Lr18K_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	_ghczmprim_GHCziTypes_zdtcDouble_closure
	.quad	_ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.data
	.balign 8
_Lr18L_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	_ghczmprim_GHCziTypes_zdtcChar_closure
	.quad	_ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.data
	.balign 8
_Lr18M_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	_ghczmprim_GHCziTypes_zdtcInt_closure
	.quad	_ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.data
	.balign 8
_Lr18N_closure:
	.quad	_ghczmprim_GHCziTypes_ZC_con_info
	.quad	_Lr18L_closure+1
	.quad	_ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.data
	.balign 8
_Lr18O_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	_ghczmprim_GHCziTypes_zdtcList_closure
	.quad	_Lr18N_closure+2
	.quad	0
.data
	.balign 8
_Lr18Q_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18P_bytes
.data
	.balign 8
	.globl _A_zdtcT_closure
_A_zdtcT_closure:
	.quad	_ghczmprim_GHCziTypes_TyCon_con_info
	.quad	_A_zdtrModule_closure+1
	.quad	_Lr18Q_closure+1
	.quad	_ghczmprim_GHCziTypes_krepzdzt_closure
	.quad	489779878035045485
	.quad	-2791301200687604951
	.quad	0
	.quad	0
.data
	.balign 8
_Lr18R_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepTyConApp_con_info
	.quad	_A_zdtcT_closure+1
	.quad	_ghczmprim_GHCziTypes_ZMZN_closure+1
	.quad	0
.data
	.balign 8
_Lr18T_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18S_bytes
.data
	.balign 8
	.globl _A_zdtczqA_closure
_A_zdtczqA_closure:
	.quad	_ghczmprim_GHCziTypes_TyCon_con_info
	.quad	_A_zdtrModule_closure+1
	.quad	_Lr18T_closure+1
	.quad	_Lr18R_closure+1
	.quad	4131119868509267208
	.quad	6989093181304870272
	.quad	0
	.quad	0
.data
	.balign 8
_Lr18U_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	_Lr18M_closure+1
	.quad	_Lr18R_closure+1
	.quad	0
.data
	.balign 8
_Lr18W_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18V_bytes
.data
	.balign 8
	.globl _A_zdtczqB_closure
_A_zdtczqB_closure:
	.quad	_ghczmprim_GHCziTypes_TyCon_con_info
	.quad	_A_zdtrModule_closure+1
	.quad	_Lr18W_closure+1
	.quad	_Lr18U_closure+4
	.quad	5086907636676283934
	.quad	1048340319830340233
	.quad	0
	.quad	0
.data
	.balign 8
_Lr18X_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	_Lr18K_closure+1
	.quad	_Lr18R_closure+1
	.quad	0
.data
	.balign 8
_Lr18Y_closure:
	.quad	_ghczmprim_GHCziTypes_KindRepFun_con_info
	.quad	_Lr18O_closure+1
	.quad	_Lr18X_closure+4
	.quad	0
.data
	.balign 8
_Lr190_closure:
	.quad	_ghczmprim_GHCziTypes_TrNameS_con_info
	.quad	_Lr18Z_bytes
.data
	.balign 8
	.globl _A_zdtczqC_closure
_A_zdtczqC_closure:
	.quad	_ghczmprim_GHCziTypes_TyCon_con_info
	.quad	_A_zdtrModule_closure+1
	.quad	_Lr190_closure+1
	.quad	_Lr18Y_closure+4
	.quad	-6453843342605715512
	.quad	-8949152671181481791
	.quad	0
	.quad	0
.data
	.balign 8
_Lu1zJ_srt:
	.quad	_stg_SRT_1_info
	.quad	_base_GHCziFloat_zdfNumDouble_closure
	.quad	0
.data
	.balign 8
_Lu1zK_srt:
	.quad	_stg_SRT_3_info
	.quad	_base_GHCziReal_fromIntegral_closure
	.quad	_base_GHCziFloat_zdfNumDouble_closure
	.quad	_base_GHCziReal_zdfIntegralInt_closure
	.quad	0
.data
	.balign 8
_Lu1zL_srt:
	.quad	_stg_SRT_1_info
	.quad	_base_GHCziNum_zdfNumInt_closure
	.quad	0
.data
	.balign 8
_Lu1zM_srt:
	.quad	_stg_SRT_3_info
	.quad	_Lu1zJ_srt
	.quad	_Lu1zK_srt
	.quad	_Lu1zL_srt
	.quad	0
.text
	.balign 8
	.quad	2
	.long	18
	.long	_Lu1zL_srt-(_Ls1dx_info)+0
_Ls1dx_info:
Lc1z3:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1z4
Lc1z5:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x15, [ x17, 16 ]
	ldr x17, [ x17, 24 ]
	adrp x23, _base_GHCziNum_zdfNumInt_closure@page
	add x23, x23, _base_GHCziNum_zdfNumInt_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -40 ]
	str x15, [ x20, -32 ]
	str x17, [ x20, -24 ]
	sub x20, x20, #40
	b _base_GHCziNum_zt_info
Lc1z4:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1zK_srt-(_Ls1dC_info)+0
_Ls1dC_info:
Lc1zc:
	mov x17, x22
	sub x15, x20, #16
	cmp x15, x28
	b.lo Lc1zd
Lc1ze:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	mov x25, x17
	adrp x24, _base_GHCziFloat_zdfNumDouble_closure@page
	add x24, x24, _base_GHCziFloat_zdfNumDouble_closure@pageoff
	adrp x23, _base_GHCziReal_zdfIntegralInt_closure@page
	add x23, x23, _base_GHCziReal_zdfIntegralInt_closure@pageoff
	adrp x22, _base_GHCziReal_fromIntegral_closure@page
	add x22, x22, _base_GHCziReal_fromIntegral_closure@pageoff
	sub x20, x20, #16
	b _stg_ap_ppp_fast
Lc1zd:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	1
	.long	16
	.long	_Lu1zJ_srt-(_Ls1dB_info)+0
_Ls1dB_info:
Lc1zk:
	mov x17, x22
	sub x15, x20, #40
	cmp x15, x28
	b.lo Lc1zl
Lc1zm:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1zo
Lc1zn:
	adrp x15, _stg_upd_frame_info@page
	add x15, x15, _stg_upd_frame_info@pageoff
	str x15, [ x20, -16 ]
	str x17, [ x20, -8 ]
	ldr x17, [ x17, 16 ]
	adrp x15, _ghczmprim_GHCziTypes_Dzh_con_info@page
	add x15, x15, _ghczmprim_GHCziTypes_Dzh_con_info@pageoff
	str x15, [ x21, -8 ]
	mov x15, #0
	movk x15, #0, lsl #16
	movk x15, #0, lsl #32
	movk x15, #16376, lsl #48
	fmov d31, x15
	str d31, [ x21 ]
	sub x15, x21, #7
	adrp x23, _base_GHCziFloat_zdfNumDouble_closure@page
	add x23, x23, _base_GHCziFloat_zdfNumDouble_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -40 ]
	str x17, [ x20, -32 ]
	str x15, [ x20, -24 ]
	sub x20, x20, #40
	b _base_GHCziNum_zt_info
Lc1zo:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1zl:
	mov x22, x17
	ldr x17, [ x19, -16 ]
	br x17
.text
	.balign 8
	.quad	8589934607
	.quad	1
	.long	14
	.long	0
	.globl _A_f_info
_A_f_info:
Lc1zu:
	mov x17, x24
	mov x15, x23
	sub x14, x20, #24
	cmp x14, x28
	b.lo Lc1zv
Lc1zw:
	adrp x14, _Lc1yT_info@page
	add x14, x14, _Lc1yT_info@pageoff
	str x14, [ x20, -16 ]
	mov x22, x17
	str x15, [ x20, -8 ]
	sub x20, x20, #16
	and x17, x22, #7
	cbnz x17, Lc1yT
Lc1yU:
	ldr x17, [ x22 ]
	br x17
	.quad	1
	.long	30
	.long	_Lu1zM_srt-(_Lc1yT_info)+0
_Lc1yT_info:
Lc1yT:
	ldr x15, [ x20, 8 ]
	mov x17, x22
	and x14, x17, #7
	mov w13, #3
	cmp x14, x13
	b.lo Lu1zI
Lc1zs:
	add x21, x21, #48
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1zH
Lc1zG:
	ldr x17, [ x17, 13 ]
	adrp x14, _Ls1dC_info@page
	add x14, x14, _Ls1dC_info@pageoff
	str x14, [ x21, -40 ]
	str x15, [ x21, -24 ]
	sub x15, x21, #40
	adrp x14, _Ls1dB_info@page
	add x14, x14, _Ls1dB_info@pageoff
	str x14, [ x21, -16 ]
	str x17, [ x21 ]
	sub x17, x21, #16
	adrp x23, _base_GHCziFloat_zdfNumDouble_closure@page
	add x23, x23, _base_GHCziFloat_zdfNumDouble_closure@pageoff
	adrp x14, _stg_ap_pp_info@page
	add x14, x14, _stg_ap_pp_info@pageoff
	str x14, [ x20, -8 ]
	str x17, [ x20 ]
	str x15, [ x20, 8 ]
	sub x20, x20, #8
	b _base_GHCziNum_zp_info
Lu1zI:
	mov w13, #2
	cmp x14, x13
	b.lo Lc1zq
Lc1zr:
	add x21, x21, #32
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1zE
Lc1zD:
	ldr x17, [ x17, 6 ]
	adrp x14, _Ls1dx_info@page
	add x14, x14, _Ls1dx_info@pageoff
	str x14, [ x21, -24 ]
	str x15, [ x21, -8 ]
	str x17, [ x21 ]
	sub x17, x21, #24
	mov x25, x17
	adrp x24, _base_GHCziFloat_zdfNumDouble_closure@page
	add x24, x24, _base_GHCziFloat_zdfNumDouble_closure@pageoff
	adrp x23, _base_GHCziReal_zdfIntegralInt_closure@page
	add x23, x23, _base_GHCziReal_zdfIntegralInt_closure@pageoff
	adrp x22, _base_GHCziReal_fromIntegral_closure@page
	add x22, x22, _base_GHCziReal_fromIntegral_closure@pageoff
	add x20, x20, #16
	b _stg_ap_ppp_fast
Lc1zq:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1zB
Lc1zA:
	adrp x17, _ghczmprim_GHCziTypes_Dzh_con_info@page
	add x17, x17, _ghczmprim_GHCziTypes_Dzh_con_info@pageoff
	str x17, [ x21, -8 ]
	fmov d31, xzr
	str d31, [ x21 ]
	sub x17, x21, #7
	mov x22, x17
	add x20, x20, #16
	ldr x17, [ x20 ]
	br x17
Lc1zv:
	mov x24, x17
	mov x23, x15
	adrp x22, _A_f_closure@page
	add x22, x22, _A_f_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
Lc1zB:
	mov w15, #16
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
Lc1zE:
	mov w15, #32
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
Lc1zH:
	mov w15, #48
	str x15, [ x19, 904 ]
	mov x22, x17
	b _stg_gc_unpt_r1
.data
	.balign 8
	.globl _A_f_closure
_A_f_closure:
	.quad	_A_f_info
	.quad	_Lu1zM_srt
	.quad	0
.data
	.balign 8
	.globl _A_A_closure
_A_A_closure:
	.quad	_A_A_con_info
.text
	.balign 8
	.quad	4294967301
	.quad	0
	.long	14
	.long	0
	.globl _A_B_info
_A_B_info:
Lc1AG:
	mov x17, x23
Lc1AI:
	add x21, x21, #16
	ldr x15, [ x19, 856 ]
	cmp x21, x15
	b.hi Lc1AK
Lc1AJ:
	adrp x15, _A_B_con_info@page
	add x15, x15, _A_B_con_info@pageoff
	str x15, [ x21, -8 ]
	str x17, [ x21 ]
	sub x17, x21, #6
	mov x22, x17
	ldr x17, [ x20 ]
	br x17
Lc1AK:
	mov w15, #16
	str x15, [ x19, 904 ]
Lc1AH:
	mov x23, x17
	adrp x22, _A_B_closure@page
	add x22, x22, _A_B_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
	.globl _A_B_closure
_A_B_closure:
	.quad	_A_B_info
.text
	.balign 8
	.quad	8589934607
	.quad	0
	.long	14
	.long	0
	.globl _A_C_info
_A_C_info:
Lc1AY:
	mov x17, x24
	mov x15, x23
Lc1B0:
	add x21, x21, #24
	ldr x14, [ x19, 856 ]
	cmp x21, x14
	b.hi Lc1B2
Lc1B1:
	adrp x14, _A_C_con_info@page
	add x14, x14, _A_C_con_info@pageoff
	str x14, [ x21, -16 ]
	str x15, [ x21, -8 ]
	str x17, [ x21 ]
	sub x17, x21, #13
	mov x22, x17
	ldr x17, [ x20 ]
	br x17
Lc1B2:
	mov w14, #24
	str x14, [ x19, 904 ]
Lc1AZ:
	mov x24, x17
	mov x23, x15
	adrp x22, _A_C_closure@page
	add x22, x22, _A_C_closure@pageoff
	ldr x17, [ x19, -8 ]
	br x17
.data
	.balign 8
	.globl _A_C_closure
_A_C_closure:
	.quad	_A_C_info
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_i1Bc_str:
	.string "main:A.A"
.text
	.balign 8
	.quad	_i1Bc_str-(_A_A_con_info)+0
	.quad	4294967296
	.long	3
	.long	0
	.globl _A_A_con_info
_A_A_con_info:
Lc1Bb:
	add x22, x22, #1
	ldr x17, [ x20 ]
	br x17
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_i1Bi_str:
	.string "main:A.B"
.text
	.balign 8
	.quad	_i1Bi_str-(_A_B_con_info)+0
	.quad	1
	.long	2
	.long	1
	.globl _A_B_con_info
_A_B_con_info:
Lc1Bh:
	add x22, x22, #2
	ldr x17, [ x20 ]
	br x17
.section	__TEXT,__cstring,cstring_literals
	.balign 8
_i1Bo_str:
	.string "main:A.C"
.text
	.balign 8
	.quad	_i1Bo_str-(_A_C_con_info)+0
	.quad	2
	.long	4
	.long	2
	.globl _A_C_con_info
_A_C_con_info:
Lc1Bn:
	add x22, x22, #3
	ldr x17, [ x20 ]
	br x17
.ident "GHC 9.8.4"
