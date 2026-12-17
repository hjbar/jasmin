val compile_prog :
  (module Arch_full.Arch_wasm
     with type reg = 'reg
      and type regx = 'regx
      and type xreg = 'xreg
      and type rflag = 'rflag
      and type cond = 'cond
      and type asm_op = Wasm_instr_decl.wasm_op
      and type extra_op = 'extra_op) ->
  (unit, (Wasm_instr_decl.wasm_op, 'extra_op) Arch_extra.extended_op_gen) Prog.sprog ->
  Wasm_ast.wasm_module
