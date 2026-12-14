From elpi.apps Require Import derive.std.
From mathcomp Require Import ssreflect ssrfun ssrbool eqtype fintype ssralg.
From mathcomp Require Import word_ssrZ.

Require Import
  expr
  flag_combination
  sem_type
  shift_kind
  strings
  utils
  wsize.

Require Import
  arch_decl
  arch_utils.

(* --------------------------------------------- *)
Definition wasm_reg_size := U32.
Definition wasm_xreg_size := U64.

(* -------------------------------------------------------------------- *)
(* Registers. *)

#[only(eqbOK)] derive
Variant register : Type := RSP.

#[ export ]
Instance eqTC_register : eqTypeC register :=
  { ceqP := register_eqb_OK }.

Canonical wasm_register_eqType := @ceqT_eqType _ eqTC_register.

Definition registers :=
  [:: RSP].


Lemma register_fin_axiom : Finite.axiom registers.
Proof. by case. Qed.

#[ export ]
Instance finTC_register : finTypeC register :=
  {
    cenum  := registers;
    cenumP := register_fin_axiom;
  }.

Canonical register_finType := @cfinT_finType _ finTC_register.

Definition register_to_string (r : register) : string :=
  match r with
  | RSP => "RSP"
  end.

#[ export ]
Instance reg_toS : ToString (lword wasm_reg_size) register :=
  {| category  := "register"
   ; to_string := register_to_string
  |}.


(* -------------------------------------------------------------------- *)
(* Conditions. *)

#[only(eqbOK)] derive
Variant condt : Type := dummy_condt.

#[ export ]
Instance eqTC_condt : eqTypeC condt :=
  { ceqP := condt_eqb_OK }.

Canonical condt_eqType := @ceqT_eqType _ eqTC_condt.

(* -------------------------------------------------------------------- *)
(* Dummy Flag combinations. *)

(* TODO: should we fail/return None instead of this dummy? *)
Definition wasm_fc_of_cfc (cfc : combine_flags_core) : flag_combination :=
  FCVar0 .

#[global]
Instance wasm_fcp : FlagCombinationParams :=
  {
    fc_of_cfc := wasm_fc_of_cfc;
  }.

(* -------------------------------------------------------------------- *)
(* Architecture declaration. *)

Notation register_ext := empty.
Notation xregister := empty.
Notation rflag := empty.

(* Immediate conditions for WASM *)
#[only(eqbOK)] derive
Variant wasm_caimm_cond :=
  (* laneidx *)
  | CAimmC_wasm_8bits_unsigned
  (*
    labelidx, funcidx, typeidx, tableidx,
    memidx, localidx, globalidx, elemidx,
    dataidx, tagidx, fieldidx, mem_align,
    mem_offset
  *)
  | CAimmC_wasm_32bits_unsigned
  (* i32.const *)
  | CAimmC_wasm_32bits_signed
  (* i64.const *)
  | CAimmC_wasm_64bits_signed
  (* v128.const *)
  | CAimmC_wasm_128bits_word.


#[ export ]
Instance eqTC_wasm_caimm_cond : eqTypeC wasm_caimm_cond :=
  { ceqP := wasm_caimm_cond_eqb_OK }.

Definition wasm_check_CAimm (checker : wasm_caimm_cond) ws (w : word ws) : bool :=
  match checker with
  | CAimmC_wasm_8bits_unsigned =>
      let i := wunsigned w in
      (i <=? (2 ^ 8 - 1))%Z
  | CAimmC_wasm_32bits_unsigned =>
      let i := wunsigned w in
      (i <=? (2 ^ 32 - 1))%Z
  | CAimmC_wasm_32bits_signed =>
      let i := wsigned w in
      (-(2 ^ 32) <=? i)%Z && (i <=? (2 ^ 32 - 1))%Z
  | CAimmC_wasm_64bits_signed =>
      let i := wunsigned w in
      (i <=? (2 ^ 64 - 1))%Z
  | CAimmC_wasm_128bits_word =>
      let i := wunsigned w in
      (i <=? (2 ^ 128 - 1))%Z
  end.

Definition wasm_caimm_cond_pp (checker : wasm_caimm_cond) : string :=
  match checker with
  | CAimmC_wasm_8bits_unsigned => "[0, 2^8-1]"
  | CAimmC_wasm_32bits_unsigned => "[0, 2^32-1]"
  | CAimmC_wasm_32bits_signed => "[-2^32, 2^32-1]"
  | CAimmC_wasm_64bits_signed => "[0, 2^64-1]"
  | CAimmC_wasm_128bits_word => "[0, 2^128-1]"
  end.

#[ export ]
Instance wasm_decl : arch_decl register register_ext xregister rflag condt :=
  { reg_size  := wasm_reg_size
  ; xreg_size := wasm_xreg_size
  ; cond_eqC  := eqTC_condt
  ; toS_r     := reg_toS
  ; toS_rx    := empty_toS lword32
  ; toS_x     := empty_toS lword64
  ; toS_f     := empty_toS lbool
  ; reg_size_neq_xreg_size := refl_equal
  ; ad_rsp := RSP
  ; ad_fcp := wasm_fcp
  ; caimm_cond := wasm_caimm_cond
  ; caimm_cond_eqC := eqTC_wasm_caimm_cond
  ; caimm_cond_pp := wasm_caimm_cond_pp
  ; check_CAimm := wasm_check_CAimm
  ; camem_cond := unit
  ; camem_cond_eqC := eqTC_unit
  ; camem_cond_pp := fun _ => [::]
  ; check_CAmem := fun _ _ => true
  }.

Definition wasm_linux_call_conv : calling_convention :=
let saved_regs := map ARReg [:: RSP ] in
{| callee_saved := saved_regs
 ; callee_saved_not_bool := erefl true
 ; callee_saved_has_rsp := erefl true
 ; syscall_preserved := saved_regs
 ; syscall_preserved_subset := erefl true
 ; call_reg_args  := [::]
 ; call_xreg_args := [::]
 ; call_reg_ret   := [::]
 ; call_xreg_ret  := [::]
 ; call_reg_ret_uniq := erefl true;
|}.

Definition wasm_internal_call_conv : internal_calling_convention :=
  {| icall_reg   := [::]
   ; icall_regx  := [::]
   ; icall_xreg  := [::]
   ; icall_rflag := [::]
  |}.
