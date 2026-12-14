(* special WASM instruction set *)

From elpi.apps Require Import derive.std.
From mathcomp Require Import ssreflect ssrfun ssrbool seq eqtype ssralg.
From mathcomp Require Import word_ssrZ.

Require Import
  sem_type
  shift_kind
  strings
  utils
  word.
Require xseq.
Require Import
  sopn
  arch_decl
  arch_utils.
Require Import wasm_decl.


Module E.
  Definition no_semantics : error := ErrType.
End E.

(* -------------------------------------------------------------------- *)
(* Helpers. *)

Definition signs :=
  [:: Signed; Unsigned].

Definition velems :=
  [:: VE8 ; VE16 ; VE32 ; VE64 ].

Definition wasm_lane_mask (velem : velem) : Z :=
  wsize_bits (wsize_of_velem velem) - 1.

Definition wasm_velem_conv_wsize (velem : velem) : wsize :=
  match velem with
  | VE64 => U64
  | VE32 | VE16 | VE8 => U32
  end.

Definition wasm_lane_min_index (_ : velem) : Z :=
  0.

Definition wasm_lane_max_index (velem : velem) : Z :=
  (128 / wsize_bits (wsize_of_velem velem)) - 1.

Definition wasm_lane_index_in_bounds (velem : velem) (idx : nat) : seq safety_cond :=
  let min_idx := IConst (wasm_lane_min_index velem) in
  let max_idx := IConst (wasm_lane_max_index velem) in
  let idx := sc_toint Unsigned U8 idx in
  [:: sc_lei min_idx idx; sc_lei idx max_idx ].

Definition ak_reg_imm8_reg : i_args_kinds :=
    [:: [:: [:: CAreg ]; [:: CAimm_sz U8 ]; [:: CAreg ] ] ].

Definition ak_reg_imm128_reg_reg : i_args_kinds :=
  [:: [:: [:: CAreg ]; [:: CAimm_sz U128 ]; [:: CAreg ] ; [:: CAreg ] ] ].

Definition ak_reg_imm8_reg_reg : i_args_kinds :=
  [:: [:: [:: CAreg ]; [:: CAimm_sz U8 ]; [:: CAreg ] ; [:: CAreg ] ] ].

Definition wasm_unsafe_instr tin in_ tout out_ semi args_kinds nargs
  eq_size jazz_name check_dest safe asm_name wf dflt : instr_desc_t :=
  {|
    id_valid := true;
    id_msb_flag := MSB_MERGE;
    id_tin := tin;
    id_in := in_;
    id_tout := tout;
    id_out := out_;
    id_semi_total := semi;
    id_args_kinds := args_kinds;
    id_nargs := nargs;
    id_eq_size := eq_size;
    id_str_jas := jazz_name;
    id_check_dest := check_dest;
    id_safe := safe;
    id_err := ErrSemUndef;
    id_init := [:: IBool true ];
    id_doit := DOIT;
    id_pp_asm := asm_name;
    id_wf := wf;
    id_init_dflt := dflt;
  |}.

Definition wasm_safe_instr tin in_ tout out_ semi args_kinds nargs
  eq_size jazz_name check_dest asm_name wf dflt : instr_desc_t :=
  let safe := [:: IBool true ] in
  @wasm_unsafe_instr tin in_ tout out_ semi args_kinds nargs
    eq_size jazz_name check_dest safe asm_name wf dflt.

Definition wasm_vec_unsafe_unop_gen_instr tin tout semi args_kinds
  eq_size jazz_name check_dest safe asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 2 in
  @wasm_unsafe_instr tin in_ tout out_ semi args_kinds nargs eq_size
    jazz_name check_dest safe asm_name wf dflt.

Definition wasm_vec_unop_gen_instr tin tout semi args_kinds eq_size
  jazz_name check_dest asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 2 in
  @wasm_safe_instr tin in_ tout out_ semi args_kinds nargs eq_size
    jazz_name check_dest asm_name wf dflt.

Definition wasm_vec_unsafe_unop_eq_instr semi jazz_name
  safe asm_name wf : instr_desc_t :=
  let tin := [:: lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  @wasm_vec_unsafe_unop_gen_instr tin tout semi args_kinds
    eq_size jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_unop_eq_instr semi jazz_name asm_name : instr_desc_t :=
  let tin := [:: lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  let wf := refl_equal in
  @wasm_vec_unop_gen_instr tin tout semi args_kinds
    eq_size jazz_name check_dest asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_unsafe_binop_gen_instr tin tout semi args_kinds
  eq_size jazz_name check_dest safe asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1; Ea 2 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 3 in
  @wasm_unsafe_instr tin in_ tout out_ semi args_kinds nargs
    eq_size jazz_name check_dest safe asm_name wf dflt.

Definition wasm_vec_binop_gen_instr tin tout semi args_kinds
  eq_size jazz_name check_dest asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1; Ea 2 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 3 in
  @wasm_safe_instr tin in_ tout out_ semi args_kinds nargs
    eq_size jazz_name check_dest asm_name wf dflt.

Definition wasm_vec_unsafe_binop_eq_instr semi jazz_name safe asm_name wf
  : instr_desc_t :=
  let tin := [:: lword U128; lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  @wasm_vec_unsafe_binop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_binop_eq_instr semi jazz_name asm_name : instr_desc_t :=
  let tin := [:: lword U128; lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  let wf := refl_equal in
  @wasm_vec_binop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_unsafe_trinop_gen_instr tin tout semi args_kinds
  eq_size jazz_name check_dest safe asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1; Ea 2; Ea 3 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 4 in
  @wasm_unsafe_instr tin in_ tout out_ semi args_kinds nargs eq_size
    jazz_name check_dest safe asm_name wf dflt.

Definition wasm_vec_trinop_gen_instr tin tout semi args_kinds eq_size
  jazz_name check_dest asm_name wf dflt : instr_desc_t :=
  let in_ := [:: Ea 1; Ea 2; Ea 3 ] in
  let out_ := [:: Ea 0 ] in
  let nargs := 4 in
  @wasm_safe_instr tin in_ tout out_ semi args_kinds nargs eq_size
  jazz_name check_dest asm_name wf dflt.

Definition wasm_vec_unsafe_trinop_eq_instr semi jazz_name safe asm_name wf
  : instr_desc_t :=
  let tin := [:: lword U128; lword U128; lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  @wasm_vec_unsafe_trinop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_trinop_eq_instr semi jazz_name asm_name : instr_desc_t :=
  let tin := [:: lword U128; lword U128; lword U128 ] in
  let tout := [:: lword U128] in
  let args_kinds := ak_reg_reg_reg in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  let wf := refl_equal in
  @wasm_vec_trinop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest asm_name wf (init_dflt_true erefl erefl).

Definition wasm_vec_shift_instr semi jazz_name asm_name : instr_desc_t :=
  let tin := [:: lword U128; lword U32 ] in
  let in_ := [:: Ea 1; Ea 2 ] in
  let tout := [:: lword U128] in
  let out_ := [:: Ea 0 ] in
  let args_kinds := ak_reg_reg_reg in
  let nargs := 3 in
  let eq_size := refl_equal in
  let check_dest := refl_equal in
  let wf := refl_equal in
  @wasm_vec_binop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest asm_name wf (init_dflt_true erefl erefl).

(* -------------------------------------------------------------------- *)
(* Printing. *)

Definition string_of_signed_ve_sz (ve:velem) (sz:wsize) : string :=
  match ve, sz with
  | VE8, U16 => "2s8"
  | VE8, U32 => "4s8"
  | VE16, U32 => "2s16"
  | VE8, U64 => "8s8"
  | VE16, U64 => "4s16"
  | VE32, U64 => "2s32"
  | VE64, U64 => "1s64"
  | VE8 , U128 => "16s8"
  | VE16, U128 => "8s16"
  | VE32, U128 => "4s32"
  | VE64, U128 => "2s64"
  | VE8 , U256 => "32s8"
  | VE16, U256 => "16s16"
  | VE32, U256 => "8s32"
  | VE64, U256 => "4s64"
  | _,    _    => "ERROR: please repport"
  end.

Definition pp_sign_ve_sz (s: string) (sign : signedness) (ve: velem) (sz: wsize) (_: unit)
  : string :=
  s ++
  "_" ++
  (match sign with Signed => "s" | Unsigned => "u" end)%string ++
  (match sign with Signed => string_of_signed_ve_sz | Unsigned => string_of_ve_sz end) ve sz.

Definition pp_name name args :=
  {|
    pp_aop_name := name;
    pp_aop_ext := PP_name;
    pp_aop_args := map (PPa_full reg_size) args;
  |}.

Definition wasm_vec128_pp_asm (op : string) (sign : option signedness)
  : asm_args -> pp_asm_op :=
  pp_name (
    "v128."
    ++
    op
    ++
    match sign with
    | None => ""
    | Some Signed => "_s"
    | Some Unsigned => "_u"
    end
  ).

Definition wasm_vec128_velem_pp_asm (op : string) (sign : option signedness) (velem : velem)
  : asm_args -> pp_asm_op :=
  pp_name (
    "i"
    ++
    match velem with
    | VE8 => "8x16"
    | VE16 => "16x8"
    | VE32 => "32x4"
    | VE64 => "64x2"
    end
    ++
    "."
    ++
    op
    ++
    match sign with
    | None => ""
    | Some Signed => "_s"
    | Some Unsigned => "_u"
    end
  ).

Definition primV {A : Type} (ws : wsize) (f : velem -> A) : prim_constructor A :=
  PrimX86
    (map (fun v => PVv v ws) velems)
    (fun v => if v is PVv velem ws then Some (f velem) else None).

Definition primV128 {A : Type} (f : velem -> A) : prim_constructor A :=
  primV U128 f.

Definition primSV {A : Type} (ws : wsize) (f : (signedness * velem) -> A)
  : prim_constructor A :=
  PrimX86
    (List.flat_map (fun s => map (fun ve => PVsv s ve ws) velems) signs)
    (fun v => if v is PVsv sign velem ws then Some (f (sign, velem)) else None).

Definition primSV128 {A : Type} (f : (signedness * velem) -> A) : prim_constructor A :=
  primSV U128 f.

(* -------------------------------------------------------------------- *)
(* WASM 32I Base Integer instructions (operators). *)

#[only(eqbOK)] derive
Variant wasm_op : Type :=
| SPLAT of velem (* Vectorized splat instruction *)
| EXTRACT_LANE of signedness * velem (* Vectorized extract lane instruction *)
| REPLACE_LANE of velem (* Vectorized replace lane instruction *)
| SWIZZLE (* Swizzle i8x16 interpretation *)
| SHUFFLE (* Shuffle i8x16 interpretation *)
| BITSELECT (* Vectorized bitselect instruction *)
| VSHL of velem (* Vectorized Shift Left Logical instruction *)
| VSHR of signedness * velem (* Vectorized Shift Right Signed/Unsigned instruction *)
| VMAX of signedness * velem (* Vectorized Maximum Signed/Unsigned instruction *)
| VMIN of signedness * velem (* Vectorized Minimum Signed/Unsigned instruction *)
.

#[ export ]
Instance eqTC_wasm_op : eqTypeC wasm_op :=
  { ceqP := wasm_op_eqb_OK }.

Canonical wasm_op_eqType := @ceqT_eqType _ eqTC_wasm_op.

(* -------------------------------------------------------------------- *)
(* Instruction semantics and description. *)


(* SPLAT. *)

Definition wasm_splat_semi (velem : velem) (c : word (wasm_velem_conv_wsize velem))
  : word U128 := wpbroadcast U128 c.

Definition wasm_SPLAT_instr (velem : velem) : instr_desc_t :=
  let tin := [:: lword (wasm_velem_conv_wsize velem) ] in
  let tout := [:: lword U128 ] in
  let semi := @wasm_splat_semi velem in
  let args_kinds := ak_reg_reg in
  let eq_size := refl_equal in
  let jazz_name := pp_ve_sz "SPLAT" velem U128 in
  let check_dest := refl_equal in
  let asm_name := wasm_vec128_velem_pp_asm "splat" None velem in
  let wf := refl_equal in
  @wasm_vec_unop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest asm_name wf (init_dflt_true erefl erefl).

Definition prim_SPLAT : string * prim_constructor wasm_op :=
  ("SPLAT"%string, primV128 SPLAT).


(* EXTRACT_LANE. *)

Definition wasm_extract_lane_tin := [:: lword U8; lword U128 ].
Definition wasm_extract_lane_tout velem := [:: lword (wasm_velem_conv_wsize velem) ].

Definition wasm_extract_lane_semi (sign : signedness) (velem : velem) (i : word U8)
  (v : word U128) : word (wasm_velem_conv_wsize velem) :=
  let val :=
    nth (0%w : word (wsize_of_velem velem))
    (split_vec velem v) (Z.to_nat (wunsigned i))
  in
  match velem, sign
  return word (wsize_of_velem velem) -> word (wasm_velem_conv_wsize velem)
  with
  | (VE8  | VE16), Unsigned => fun val => wrepr U32 (wunsigned val)
  | (VE8  | VE16), Signed   => fun val => wrepr U32 (wsigned   val)
  | (VE32 | VE64), _        => fun val => val
  end val.

Definition wasm_extract_lane_safe (velem : velem) : seq safety_cond :=
  wasm_lane_index_in_bounds velem 0.

Lemma wasm_extract_lane_wf (velem : velem) :
  Datatypes.is_true
    [&& all (safety_cond_wt [seq eval_ltype i | i <- wasm_extract_lane_tin])
        (wasm_extract_lane_safe velem),
        all (safety_cond_wt [seq eval_ltype i | i <- wasm_extract_lane_tin])
        [:: IBool true ],
        ssrnat.eqn (size [:: IBool true ]) (size (wasm_extract_lane_tout velem))
      & ~~ is_ErrType ErrSemUndef].
Proof. by vm_compute. Qed.

Definition wasm_EXTRACT_LANE_instr (sign : signedness) (velem : velem) : instr_desc_t :=
  let tin := wasm_extract_lane_tin in
  let tout := wasm_extract_lane_tout velem in
  let semi := wasm_extract_lane_semi sign velem in
  let args_kinds := ak_reg_imm8_reg in
  let eq_size := refl_equal in
  let jazz_name := pp_sign_ve_sz "EXTRACT_LANE" sign velem U128 in
  let check_dest := refl_equal in
  let safe := wasm_extract_lane_safe velem in
  let asm_name := wasm_vec128_velem_pp_asm "extract_lane" (Some sign) velem in
  let doit := DOIT in
  let wf := wasm_extract_lane_wf velem in
  @wasm_vec_unsafe_binop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition prim_EXTRACT_LANE : string * prim_constructor wasm_op :=
  ("EXTRACT_LANE"%string, primSV128 EXTRACT_LANE).


(* REPLACE_LANE. *)

Definition wasm_replace_lane_tin velem :=
  [:: lword U8; lword U128; lword (wasm_velem_conv_wsize velem) ].
Definition wasm_replace_lane_tout := [:: lword U128 ].

Definition wasm_replace_lane_semi (velem : velem) (i : word U8) (v : word U128)
  (c : word (wasm_velem_conv_wsize velem)) : word U128 := wpinsr v c i.

Definition wasm_replace_lane_safe (velem : velem) : seq safety_cond :=
  wasm_lane_index_in_bounds velem 0.

Lemma wasm_replace_lane_wf (velem : velem) :
  Datatypes.is_true
    [&& all (safety_cond_wt [seq eval_ltype i | i <- (wasm_replace_lane_tin velem)])
        (wasm_replace_lane_safe velem),
        all (safety_cond_wt [seq eval_ltype i | i <- (wasm_replace_lane_tin velem)])
        [:: IBool true ],
        ssrnat.eqn (size [:: [:: IBool true ] ]) (size wasm_replace_lane_tout)
      & ~~ is_ErrType ErrSemUndef].
Proof. by vm_compute. Qed.

Definition wasm_REPLACE_LANE_instr (velem : velem) : instr_desc_t :=
  let tin := wasm_replace_lane_tin velem in
  let tout := wasm_replace_lane_tout in
  let semi := @wasm_replace_lane_semi velem in
  let args_kinds := ak_reg_imm8_reg_reg in
  let eq_size := refl_equal in
  let jazz_name := pp_ve_sz "REPLACE_LANE" velem U128 in
  let check_dest := refl_equal in
  let safe := wasm_replace_lane_safe velem in
  let asm_name := wasm_vec128_velem_pp_asm "replace_lane" None velem in
  let wf := wasm_replace_lane_wf velem in
  @wasm_vec_unsafe_trinop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition prim_REPLACE_LANE : string * prim_constructor wasm_op :=
  ("REPLACE_LANE"%string, primV128 REPLACE_LANE).


(* SWIZZLE. *)

Definition wasm_swizzle_semi (v : word U128) (c : word U128) : word U128 :=
  lift2_vec U128 (@wpshufb U128) U128 v c.

Definition wasm_SWIZZLE_instr : instr_desc_t :=
  let jazz_name := pp_ve_sz "SWIZZLE" VE8 U128 in
  let pp_asm := wasm_vec128_velem_pp_asm "swizzle" None VE8 in
  wasm_vec_binop_eq_instr wasm_swizzle_semi jazz_name pp_asm.

Definition prim_SWIZZLE : string * prim_constructor wasm_op :=
  ("SWIZZLE"%string, primM SWIZZLE).


(* SHUFFLE. *)

Definition wasm_shuffle_tin := [:: lword U128; lword U128; lword U128 ].
Definition wasm_shuffle_tout := [:: lword U128 ].

Definition wasm_shuffle_semi (mask v1 v2 : word U128) : word U128 :=
  let bytes := split_vec VE8 v1 ++ split_vec VE8 v2 in
  let indices := map (fun idx => Z.to_nat (wunsigned idx)) (split_vec VE8 mask) in
  let get_byte idx := nth (0%w: word U8) bytes idx in
  make_vec U128 (map get_byte indices).

Definition wasm_shuffle_safe : seq safety_cond :=
  let mask := IVar 0 in
  let w8   (z : Z) := IOp1 (Oword_of_int U8  ) (IConst z) in
  let w128 (z : Z) := IOp1 (Oword_of_int U128) (IConst z) in
  let get_shuffle_idx (idx : Z) :=
    IOp2 (Oland U128)
      (IOp2 (Olsr U128) mask (w8 (idx * 8)%Z))
      (w128 255%Z)
  in
  let check_bounds (idx : Z) :=
    IOp2 (Olt (Cmp_w Unsigned U8)) (get_shuffle_idx idx) (w8 32%Z)
  in
  map (fun idx => check_bounds (Z.of_nat idx)) (iota 0 16).

Lemma wasm_shuffle_wf :
  Datatypes.is_true
    [&& all (safety_cond_wt [seq eval_ltype i | i <- wasm_shuffle_tin]) wasm_shuffle_safe,
        all (safety_cond_wt [seq eval_ltype i | i <- wasm_shuffle_tin]) [:: IBool true ],
        ssrnat.eqn (size [:: IBool true ]) (size wasm_shuffle_tout)
      & ~~ is_ErrType ErrSemUndef].
Proof. by vm_compute. Qed.

Definition wasm_SHUFFLE_instr : instr_desc_t :=
  let tin := wasm_shuffle_tin in
  let tout := wasm_shuffle_tout in
  let semi := wasm_shuffle_semi in
  let args_kinds := ak_reg_imm128_reg_reg in
  let eq_size := refl_equal in
  let jazz_name := pp_ve_sz "SHUFFLE" VE8 U128 in
  let check_dest := refl_equal in
  let safe := wasm_shuffle_safe in
  let asm_name := wasm_vec128_velem_pp_asm "shuffle" None VE8 in
  let wf := wasm_shuffle_wf in
  let doit := DOIT in
  @wasm_vec_unsafe_trinop_gen_instr tin tout semi args_kinds eq_size
    jazz_name check_dest safe asm_name wf (init_dflt_true erefl erefl).

Definition prim_SHUFFLE : string * prim_constructor wasm_op :=
  ("SHUFFLE"%string, primM SHUFFLE).


(* BITSELECT. *)

Definition wasm_bitselect_semi (v1 v2 mask : word U128) : word U128 :=
  wor (wand v1 mask) (wand v2 (wnot mask)).

Definition wasm_BITSELECT_instr : instr_desc_t :=
  let semi := wasm_bitselect_semi in
  let jazz_name := pp_s "BITSELECT" in
  let asm_name := wasm_vec128_pp_asm "bitselect" None in
  wasm_vec_trinop_eq_instr semi jazz_name asm_name.

Definition prim_BITSELECT : string * prim_constructor wasm_op :=
  ("BITSELECT"%string, primM BITSELECT).


(* VSHL. *)

Definition wasm_vshl_semi (velem : velem) (v : word U128) (n : word U32) : word U128 :=
  let mask := wrepr U32 (wasm_lane_mask velem) in
  let n := wunsigned (wand n mask) in
  lift1_vec (wsize_of_velem velem) (fun lane => wshl lane n) U128 v.

Definition wasm_VSHL_instr (velem : velem) : instr_desc_t :=
  let semi := wasm_vshl_semi velem in
  let jazz_name := pp_ve_sz "VSHL" velem U128 in
  let pp_asm := wasm_vec128_velem_pp_asm "shl" None velem in
  wasm_vec_shift_instr semi jazz_name pp_asm.

Definition prim_VSHL : string * prim_constructor wasm_op :=
  ("VSHL"%string, primV128 VSHL).


(* VSHR. *)

Definition wasm_vshr_semi (sign : signedness) (velem : velem) (v : word U128) (n : word U32)
  : word U128 :=
  let mask := wrepr U32 (wasm_lane_mask velem) in
  let n := wunsigned (wand n mask) in
  lift1_vec (wsize_of_velem velem)
    (fun lane =>
      match sign with
      | Unsigned => wshr lane n
      | Signed   => wsar lane n
      end)
    U128 v.

Definition wasm_VSHR_instr (sign : signedness) (velem : velem) : instr_desc_t :=
  let semi := wasm_vshr_semi sign velem in
  let jazz_name := pp_sign_ve_sz "VSHR" sign velem U128 in
  let pp_asm := wasm_vec128_velem_pp_asm "shr" (Some sign) velem in
  wasm_vec_shift_instr semi jazz_name pp_asm.

Definition prim_VSHR : string * prim_constructor wasm_op :=
  ("VSHR"%string, primSV128 VSHR).


(* VMAX. *)

Definition wasm_vmax_semi (sign : signedness) (velem : velem) (v1 v2 : word U128)
  : word U128 := wvmax sign velem v1 v2.

Definition wasm_vmax_safe (velem : velem) : seq safety_cond :=
  match velem with
  | VE64 => [:: IBool false ]
  | VE8 | VE16 | VE32 => [:: IBool true ]
  end.

Lemma wasm_vmax_wf (velem : velem) :
  let wasm_vmax_tin := [:: lword U128; lword U128 ] in
  let wasm_vmax_tout := [:: lword U128 ] in

  Datatypes.is_true
    [&& all (safety_cond_wt [seq eval_ltype i | i <- wasm_vmax_tin]) (wasm_vmax_safe velem),
        all (safety_cond_wt [seq eval_ltype i | i <- wasm_vmax_tin]) [:: IBool true ],
        ssrnat.eqn (size [:: IBool true ]) (size wasm_vmax_tout)
      & ~~ is_ErrType ErrSemUndef].
Proof. case: velem; by vm_compute. Qed.

Definition wasm_VMAX_instr (sign : signedness) (velem : velem) : instr_desc_t :=
  let semi := wasm_vmax_semi sign velem in
  let jazz_name := pp_sign_ve_sz "MAX" sign velem U128 in
  let safe := wasm_vmax_safe velem in
  let asm_name := wasm_vec128_velem_pp_asm "max" (Some sign) velem in
  let wf := wasm_vmax_wf velem in
  @wasm_vec_unsafe_binop_eq_instr semi jazz_name safe asm_name wf.

Definition prim_VMAX : string * prim_constructor wasm_op :=
  ("MAX"%string, primSV128 VMAX).


(* VMIN. *)

Definition wasm_vmin_semi (sign : signedness) (velem : velem) (v1 v2 : word U128)
  : word U128 := wvmin sign velem v1 v2.

Definition wasm_vmin_safe (velem : velem) : seq safety_cond :=
  match velem with
  | VE64 => [:: IBool false ]
  | VE8 | VE16 | VE32 => [:: IBool true ]
  end.

Lemma wasm_vmin_wf (velem : velem) :
  let wasm_vmin_tin := [:: lword U128; lword U128 ] in
  let wasm_vmin_tout := [:: lword U128 ] in

  Datatypes.is_true
    [&& all (safety_cond_wt [seq eval_ltype i | i <- wasm_vmin_tin]) (wasm_vmin_safe velem),
        all (safety_cond_wt [seq eval_ltype i | i <- wasm_vmin_tin]) [:: IBool true ],
        ssrnat.eqn (size [:: IBool true ]) (size wasm_vmin_tout)
      & ~~ is_ErrType ErrSemUndef].
Proof. case: velem; by vm_compute. Qed.

Definition wasm_VMIN_instr (sign : signedness) (velem : velem) : instr_desc_t :=
  let semi := wasm_vmin_semi sign velem in
  let jazz_name := pp_sign_ve_sz "MIN" sign velem U128 in
  let safe := wasm_vmin_safe velem in
  let asm_name := wasm_vec128_velem_pp_asm "min" (Some sign) velem in
  let wf := wasm_vmin_wf velem in
  @wasm_vec_unsafe_binop_eq_instr semi jazz_name safe asm_name wf.

Definition prim_VMIN : string * prim_constructor wasm_op :=
  ("MIN"%string, primSV128 VMIN).


(* -------------------------------------------------------------------- *)
(* Description of instructions. *)

Definition wasm_instr_desc (mn : wasm_op) : instr_desc_t :=
  match mn with
  | SPLAT velem => wasm_SPLAT_instr velem
  | EXTRACT_LANE (sign, velem) => wasm_EXTRACT_LANE_instr sign velem
  | REPLACE_LANE velem => wasm_REPLACE_LANE_instr velem
  | SWIZZLE => wasm_SWIZZLE_instr
  | SHUFFLE => wasm_SHUFFLE_instr
  | BITSELECT => wasm_BITSELECT_instr
  | VSHL velem => wasm_VSHL_instr velem
  | VSHR (sign, velem) => wasm_VSHR_instr sign velem
  | VMAX (sign, velem) => wasm_VMAX_instr sign velem
  | VMIN (sign, velem) => wasm_VMIN_instr sign velem
  end.

Definition wasm_prim_string : seq (string * prim_constructor wasm_op) := [::
  prim_SPLAT;
  prim_EXTRACT_LANE;
  prim_REPLACE_LANE;
  prim_SWIZZLE;
  prim_SHUFFLE;
  prim_BITSELECT;
  prim_VSHL;
  prim_VSHR;
  prim_VMAX;
  prim_VMIN
].

#[ export ]
Instance wasm_op_decl : asm_op_decl wasm_op :=
  {|
    instr_desc_op := wasm_instr_desc;
    prim_string := wasm_prim_string;
  |}.

Definition wasm_prog := @asm_prog _ _ _ _ _ _ _ wasm_op_decl.
