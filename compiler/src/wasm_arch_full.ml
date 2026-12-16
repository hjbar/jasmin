open Arch_decl
open Wasm_decl

module type Wasm_input = sig
  val call_conv : (register, Arch_utils.empty, Arch_utils.empty, Arch_utils.empty, condt) calling_convention

end

module Wasm_core = struct
  type reg = register
  type regx = Arch_utils.empty
  type xreg = Arch_utils.empty
  type rflag =  Arch_utils.empty
  type cond = condt
  type asm_op = Wasm_instr_decl.wasm_op
  type extra_op = Arch_utils.empty

  let atoI = X86_arch_full.atoI wasm_decl

  let asm_e =  Wasm_extra.wasm_extra atoI
  let aparams = Wasm_params.wasm_params atoI
  let known_implicits = []

  let alloc_stack_need_extra _sz = false

  let is_ct_asm_op (_o : asm_op) = true

  let is_ct_asm_extra (_o : extra_op) = true

end

module Wasm (Lowering_params : Wasm_input) : Arch_full.Core_arch_wasm
  with type reg = register
   and type regx = Arch_utils.empty
   and type xreg = Arch_utils.empty
   and type rflag = Arch_utils.empty
   and type cond = condt
   and type asm_op = Wasm_instr_decl.wasm_op
   and type extra_op = Arch_utils.empty = struct
  include Wasm_core
  include Lowering_params

  let pp_asm = Pp_wasm.print_prog

  let callstyle = Arch_full.StackDirect

  let veneer_registers = []

  let sp_min_align = Wsize.U8

  let max_store_size = Wsize.U32

  let internal_call_conv = Wasm_decl.wasm_internal_call_conv
end
