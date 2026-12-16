open Prog
open Utils

(* -------------------------------------------------------------------- *)

let error () = hierror ~loc:Lnone ~kind:"compilation error" "supposed unreachable case during explicit cast"

(* -------------------------------------------------------------------- *)

let wsize_to_gty (wsize : Wsize.wsize) : 'len gty =
  Bty (U wsize)

let ( <=@ ) ws1 ws2 =
  let open Wsize in

  match ws1, ws2 with
  | U8, _ -> true
  | U16, U8 -> false
  | U16, _ -> true
  | U32, (U8 | U16) -> false
  | U32, _ -> true
  | U64, (U8 | U16 | U32) -> false
  | U64, _ -> true
  | U128, (U8 | U16 | U32 | U64) -> false
  | U128, _ -> true
  | U256, (U8 | U16 | U32 | U64 | U128) -> false
  | U256, _ -> true

(* -------------------------------------------------------------------- *)

let simplify : 'len gexpr -> 'len gexpr = function
  | Papp1 (Ozeroext (desired, base), Papp1 (Oword_of_int base', Pconst z)) when base = base' && desired <=@ base ->
    Papp1 (Oword_of_int desired, Pconst z)
  | Papp1 (Ozeroext (desired, base), Papp1 (Ozeroext (desired', base'), expr)) when base = desired' && desired <=@ base' ->
    Papp1 (Ozeroext (desired, base'), expr)
  | _ as expr -> expr

let ext_op ~(desired : 'len gty) ~(base : 'len gty) (expr : 'len gexpr) : 'len gexpr =
  match desired, base with
  | Bty desired, Bty base -> begin
    match desired, base with
    | Bool, Bool
    | Int, Int
    | U U8, U U8
    | U U16, U U16
    | U U32, U U32
    | U U64, U U64
    | U U128, U U128
    | U U256, U U256 -> expr
    | U desired, U base -> simplify (Papp1 (Ozeroext (desired, base), expr))
    | _, _ -> error ()
  end
  | _, _ -> error ()

(* -------------------------------------------------------------------- *)

let rec explicit_expr (pd : Wsize.wsize) (gd : global_decl list) (desired : 'len gty) : 'len gexpr -> 'len gexpr =
  let explicit_expr = explicit_expr pd gd in
  let explicit_exprs = explicit_exprs pd gd in

  function
  | Pconst _z as expr ->
    let base = Bty Int in

    ext_op ~desired ~base expr
  | Pvar ggvar as expr ->
    let base = ggvar.gv.pl_desc.v_ty in

    ext_op ~desired ~base expr
  | Pload (aligned, wsize, addr) ->
    let base = wsize_to_gty wsize in
    let addr = explicit_expr (wsize_to_gty pd) addr in

    ext_op ~desired ~base (Pload (aligned, wsize, addr))
  | Papp1 (op, expr) ->
    let ty_in, base = Typing.type_of_op1 op in
    let expr = explicit_expr ty_in expr in

    ext_op ~desired ~base (Papp1 (op, expr))
  | Papp2 (op, e1, e2) ->
    let (ty_in1, ty_in2), base = Typing.type_of_op2 op in
    let e1 = explicit_expr ty_in1 e1 in
    let e2 = explicit_expr ty_in2 e2 in

    ext_op ~desired ~base (Papp2 (op, e1, e2))
  | PappN (op, es) ->
    let tys_in, base = Typing.type_of_opN op in
    let es = explicit_exprs tys_in es in

    ext_op ~desired ~base (PappN (op, es))
  | Pif (base, cond, then_, else_) ->
    let cond = explicit_expr tbool cond in
    let then_ = explicit_expr base then_ in
    let else_ = explicit_expr base else_ in

    ext_op ~desired ~base (Pif (base, cond, then_, else_))
  | Pbool _
  | Parr_init _
  | Pget _
  | Psub _ -> error ()

and explicit_exprs (pd : Wsize.wsize) (gd : global_decl list) (gtys : 'len gty list) (es : 'len gexpr list) : 'len gexpr list =
  List.map2 (explicit_expr pd gd) gtys es

(* -------------------------------------------------------------------- *)

let explicit_glval (pd : Wsize.wsize) (gd : global_decl list) : 'len glval -> 'len glval =
  let explicit_expr = explicit_expr pd gd in

  function
  | Lnone _
  | Lvar _ as glval -> glval
  | Lmem (align, wsize, loc, addr) ->
    let addr = explicit_expr (wsize_to_gty pd) addr in
    Lmem (align, wsize, loc, addr)
  | Laset _
  | Lasub _ -> error ()

let explicit_glvals (pd : Wsize.wsize) (gd : global_decl list) (glvals : 'len glval list) : 'len glval list =
  List.map (explicit_glval pd gd) glvals

(* -------------------------------------------------------------------- *)

let rec explicit_instr (pd : Wsize.wsize) (msfsize : Wsize.wsize) (asmOp : 'asm Sopn.asmOp) (gd : global_decl list)
  (ht : (funname, (int, unit, 'asm) gfunc) Hashtbl.t) ({ i_desc ; _ } as instr : ('len, 'info, 'asm) ginstr) : ('len, 'info, 'asm) ginstr =

  let explicit_expr = explicit_expr pd gd in
  let explicit_exprs = explicit_exprs pd gd in
  let explicit_glval = explicit_glval pd gd in
  let explicit_glvals = explicit_glvals pd gd in
  let explicit_instrs = explicit_instrs pd msfsize asmOp gd ht in

  let i_desc =
    match i_desc with
    | Cassgn (glval, tag, gty, expr) ->
      let glval = explicit_glval glval in
      let expr = explicit_expr gty expr in
      Cassgn (glval, tag, gty, expr)
    | Cif (cond, then_, else_) ->
      let cond = explicit_expr tbool cond in
      let then_ = explicit_instrs then_ in
      let else_ = explicit_instrs else_ in
      Cif (cond, then_, else_)
    | Cwhile (align, do_, cond, info, while_) ->
      let cond = explicit_expr tbool cond in
      let do_ = explicit_instrs do_ in
      let while_ = explicit_instrs while_ in
      Cwhile (align, do_, cond, info, while_)
    | Ccall (glvals, funname, args) ->
      let glvals = explicit_glvals glvals in
      let tys_in = (Hashtbl.find ht funname).f_tyin in
      let args = explicit_exprs tys_in args in
      Ccall (glvals, funname, args)
    | Copn (glvals, tag, op, es) ->
      let glvals = explicit_glvals glvals in
      let tys_in = List.map Conv.ty_of_cty (Sopn.sopn_tin pd msfsize asmOp op) in
      let es = explicit_exprs tys_in es in
      Copn (glvals, tag, op, es)
    | Csyscall (glvals, syscall, es) ->
      let glvals = explicit_glvals glvals in
      let s = Syscall.syscall_sig_s pd syscall in
      let tys_in = List.map Conv.ty_of_cty s.scs_tin in
      let es = explicit_exprs tys_in es in
      Csyscall (glvals, syscall, es)
    | Cassert _
    | Cfor _ -> error ()
  in
  { instr with i_desc }

and explicit_instrs (pd : Wsize.wsize) (msfsize : Wsize.wsize) (asmOp : 'asm Sopn.asmOp) (gd : global_decl list)
  (ht : (funname, (int, unit, 'asm) gfunc) Hashtbl.t) (instrs : ('len, 'info, 'asm) ginstr list) : ('len, 'info, 'asm) ginstr list =

  List.map (explicit_instr pd msfsize asmOp gd ht) instrs

(* -------------------------------------------------------------------- *)

let explicit_func (pd : Wsize.wsize) (msfsize : Wsize.wsize) (asmOp : 'asm Sopn.asmOp) (gd : global_decl list)
  (ht : (funname, (int, unit, 'asm) gfunc) Hashtbl.t) ((extra, func) : ('info, 'asm) sfundef) : ('info, 'asm) sfundef =

  (extra, { func with f_body = explicit_instrs pd msfsize asmOp gd ht func.f_body })

let explicit_funcs (pd : Wsize.wsize) (msfsize : Wsize.wsize) (asmOp : 'asm Sopn.asmOp) (gd : global_decl list)
  (ht : (funname, (int, unit, 'asm) gfunc) Hashtbl.t) (funcs : ('info, 'asm) sfundef list) : ('info, 'asm) sfundef list =

  List.map (explicit_func pd msfsize asmOp gd ht) funcs

(* -------------------------------------------------------------------- *)

let make_explicit (type reg regx xreg rflag cond asm_op extra_op)
  (module Arch : Arch_full.Arch_wasm
     with type reg = reg
      and type regx = regx
      and type xreg = xreg
      and type rflag = rflag
      and type cond = cond
      and type asm_op = asm_op
      and type extra_op = extra_op)
  (gd : global_decl list)
  ((funcs, extra) : (unit, (asm_op, extra_op) Arch_extra.extended_op_gen) sprog)
  : (unit, (asm_op, extra_op) Arch_extra.extended_op_gen) sprog =

  let ht = Hashtbl.create 16 in
  List.iter (fun (_extra, func) -> Hashtbl.replace ht func.f_name func) funcs;
  explicit_funcs Arch.pointer_data Arch.msf_size Arch.asmOp gd ht funcs, extra
