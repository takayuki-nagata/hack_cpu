import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Types

namespace HackCpuFormal.Rv32i

structure Rv32iAluOut where
  result : BitVec 32
  zero   : Bool
  deriving Repr, BEq, DecidableEq

/-- Pure specification of the 32-bit RV32I ALU (`rtl/rv32i/rv32i_alu.vhd`). -/
def rv32iAlu (a b : BitVec 32) (op : BitVec 4) : Rv32iAluOut :=
  let shamt := (b.truncate 5).toNat
  let res : BitVec 32 :=
    if op == ALU_ADD then a + b
    else if op == ALU_SUB then a - b
    else if op == ALU_SLL then a <<< shamt
    else if op == ALU_SLT then if BitVec.slt a b then 1#32 else 0#32
    else if op == ALU_SLTU then if BitVec.ult a b then 1#32 else 0#32
    else if op == ALU_XOR then a ^^^ b
    else if op == ALU_SRL then a >>> shamt
    else if op == ALU_SRA then BitVec.sshiftRight a shamt
    else if op == ALU_OR then a ||| b
    else if op == ALU_AND then a &&& b
    else if op == ALU_COPY_B then b
    else if op == ALU_COPY_A then a
    else 0#32
  { result := res, zero := res == 0#32 }

/-! ### RV32I ALU Specification Theorems -/

theorem rv32iAlu_zero_iff (a b : BitVec 32) (op : BitVec 4) :
    (rv32iAlu a b op).zero = true ↔ (rv32iAlu a b op).result = 0#32 := by
  simp [rv32iAlu]

theorem rv32iAlu_add_comm (a b : BitVec 32) :
    (rv32iAlu a b ALU_ADD).result = (rv32iAlu b a ALU_ADD).result := by
  simp only [rv32iAlu, ALU_ADD]; bv_decide

theorem rv32iAlu_sub_self_zero (a : BitVec 32) :
    (rv32iAlu a a ALU_SUB).result = 0#32 ∧ (rv32iAlu a a ALU_SUB).zero = true := by
  simp only [rv32iAlu, ALU_ADD, ALU_SUB]; bv_decide

theorem rv32iAlu_slt_range (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLT).result = 0#32 ∨ (rv32iAlu a b ALU_SLT).result = 1#32 := by
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT]

theorem rv32iAlu_sltu_range (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLTU).result = 0#32 ∨ (rv32iAlu a b ALU_SLTU).result = 1#32 := by
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU]

theorem rv32iAlu_shift_masks_low5 (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLL).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SLL).result ∧
    (rv32iAlu a b ALU_SRL).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SRL).result ∧
    (rv32iAlu a b ALU_SRA).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SRA).result := by
  have htr : (b &&& 0x1F#32).truncate 5 = b.truncate 5 := by bv_decide
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU, ALU_XOR, ALU_SRL, ALU_SRA, htr]

theorem rv32iAlu_copy_ops (a b : BitVec 32) :
    (rv32iAlu a b ALU_COPY_A).result = a ∧ (rv32iAlu a b ALU_COPY_B).result = b := by
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU, ALU_XOR, ALU_SRL, ALU_SRA,
        ALU_OR, ALU_AND, ALU_COPY_A, ALU_COPY_B]

end HackCpuFormal.Rv32i
