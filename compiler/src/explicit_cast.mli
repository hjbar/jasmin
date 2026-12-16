val make_explicit :
  (module Arch_full.Arch_wasm
     with type reg = 'reg
      and type regx = 'regx
      and type xreg = 'xreg
      and type rflag = 'rflag
      and type cond = 'cond
      and type asm_op = 'asm_op
      and type extra_op = 'extra_op) ->
  Prog.global_decl list ->
  (unit, ('asm_op, 'extra_op) Arch_extra.extended_op_gen) Prog.sprog ->
  (unit, ('asm_op, 'extra_op) Arch_extra.extended_op_gen) Prog.sprog
