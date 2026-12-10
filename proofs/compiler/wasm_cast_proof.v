From mathcomp Require Import ssreflect ssrfun ssrbool eqtype.
Require Import compiler_util psem psem_facts.
Require Import wasm_cast.
Import Utf8.

Set SsrOldRewriteGoalsOrder.  (* change Set to Unset when porting the file, then remove the line when requiring MathComp >= 2.6 *)

Section PROOF.

#[local] Existing Instance progUnit.

Context
  {asm_op syscall_state : Type}
  {wa : WithAssert}
  {ep : EstateParams syscall_state}
  {spp : SemPexprParams}
  {sip : SemInstrParams asm_op syscall_state}.

#[local] Existing Instance sCP_unit.
#[local] Existing Instance nosubword.
#[local] Existing Instance indirect_c.

Context {E E0: Type -> Type} {wE : with_Error E E0} {rE : EventRels E0}.

Context (p : prog) (ev : extra_val_t).

Notation p' := (wasm_cast_prog p).
Notation gd := (p_globs p).

Definition cast_rel (ty : atype) (v v' : value) : Prop :=
  of_val (eval_atype ty) v = of_val (eval_atype ty) v'.
Arguments cast_rel ty v v' /.

Fixpoint cast_rels (tys : seq atype) (vs vs' : values) : Prop :=
  match tys, vs, vs' with
  | ty :: tys, v :: vs, v' :: vs' => cast_rel ty v v' /\ cast_rels tys vs vs'
  | _, _, _ => vs' = vs
  end.

Lemma cast_rels_refl tys vs : cast_rels tys vs vs.
Proof. by elim: tys vs => [|ty tys ih] [|v vs] //=. Qed.

(* FIXME : inverse ? *)
Lemma cast_rel_truncate_val ty v v' :
  cast_rel ty v v' ->
  truncate_val (eval_atype ty) v = truncate_val (eval_atype ty) v'.
Proof. by rewrite /truncate_val => ->. Qed.

(* FIXME : inverse ? *)
Lemma cast_rels_truncate_vals tys vs vs' :
  cast_rels tys vs vs' ->
  mapM2 ErrType dc_truncate_val (map eval_atype tys) vs =
  mapM2 ErrType dc_truncate_val (map eval_atype tys) vs'.
Proof.
  elim: tys vs vs' => [|ty tys ih] [|v vs] [|v' vs'] //=; try by move=> ->.
  move=> [/cast_rel_truncate_val h /ih ->].
  by rewrite /dc_truncate_val /= h.
Qed.

Lemma cast_rels_app_sopn {A} tys (f : sem_prod (map eval_atype tys) (exec A)) vs vs' :
  cast_rels tys vs vs' ->
  app_sopn (map eval_atype tys) f vs = app_sopn (map eval_atype tys) f vs'.
Proof.
  elim: tys f vs vs' => [|ty tys ih] f [|v vs] [|v' vs'] //=; try by move=> ->.
  move=> [-> /ih{}ih].
  case: of_val => [x|//] /=.
  exact: ih.
Qed.

(* The casts preserve the semantics in either mode: the program is run in its
   mode, its assertions in the total mode. *)
Section MODE.

Context {sm : SemMode}.

Lemma cast_rels_exec_sopn o vs vs' :
  cast_rels (sopn_tin o) vs vs' -> exec_sopn o vs = exec_sopn o vs'.
Proof.
  move=> h.
  rewrite /exec_sopn.
  case: sopn_sem => //= semi.
  by rewrite (cast_rels_app_sopn _ h).
Qed.

Lemma cast_rels_fexec_syscall o vs vs' s :
  cast_rels (scs_tin (syscall_sig_u o)) vs vs' ->
  fexec_syscall o (mk_fstate vs s) = fexec_syscall o (mk_fstate vs' s).
Proof.
  case: o => ws n.
  case: vs vs' => [|v [|??]] [|v' vs'] //= [h <-].
  all: by rewrite /fexec_syscall /= /exec_getrandom_u /= ?h.
Qed.

Lemma on_arr_var_le {A} (v : exec value) (f1 f2 : forall n, WArray.array n -> exec A) r :
  (forall n t r, f1 n t = ok r -> f2 n t = ok r) ->
  on_arr_var v f1 = ok r -> on_arr_var v f2 = ok r.
Proof.
  move=> h.
  rewrite /on_arr_var.
  by t_xrbindP => -[] // n t -> /h.
Qed.

Lemma wrequiv_eq_fun {I1 I2 O Err} (P : rel I1 I2) (F1 : I1 -> result Err O) F2 :
  (forall i1 i2, P i1 i2 -> F1 i1 = F2 i2) -> wrequiv P F1 F2 eq.
Proof.
  move=> h i1 i2 o /h ->.
  by exists o.
Qed.

Section EXPR.

Context {wdb : enforce_defined_variables} (s : estate).

Lemma cast_eP ty e v' :
  sem_pexpr gd s (cast_e ty e) = ok v' ->
  exists2 v, sem_pexpr gd s e = ok v & cast_rel ty v' v.
Proof.
  rewrite /cast_e /cast_top.
  case: eqP => _; first by exists v'.
  case: ty (type_of_expr e) => [||??|szo] [||??|szi]; try by exists v'.
  case: ifP => hlt; last by exists v'.
  rewrite /= /sem_sop1 /sem_sop1_typed /mk_sem_op /= /check_safe /= orbT /=.
  t_xrbindP => v -> w hw <-.
  exists v => //.
  have [sz [w0 [hle -> ->]]] := to_wordI' hw.
  rewrite /= truncate_word_u truncate_word_le ?zero_extend_idem //.
  - exact: cmp_lt_le.
  exact: cmp_le_trans (cmp_lt_le hlt) hle.
Qed.
