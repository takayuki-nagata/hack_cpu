import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Types

namespace HackCpuFormal.Hack

/-- Pure specification of the Hack instruction decoder (`rtl/hack/decode.vhd`). -/
def decode (instruction : BitVec 16) : DecodedInstr :=
  if instruction.msb == false then
    -- A-instruction: 0 vvvvvvvvvvvvvvv
    { i := false
      v := instruction.truncate 15
      a := false
      c := 0#6
      d := 0#3
      j := 0#3 }
  else
    -- C-instruction: 1xx a c1c2c3c4c5c6 d1d2d3 j1j2j3
    { i := true
      v := 0#15
      a := instruction.getLsbD 12
      c := instruction.extractLsb' 6 6
      d := instruction.extractLsb' 3 3
      j := instruction.extractLsb' 0 3 }

theorem decode_a_instr (inst : BitVec 16) (h : inst.msb = false) :
    decode inst =
      { i := false, v := inst.truncate 15, a := false, c := 0#6, d := 0#3, j := 0#3 } := by
  simp [decode, h]

theorem decode_c_instr (inst : BitVec 16) (h : inst.msb = true) :
    decode inst =
      { i := true
        v := 0#15
        a := inst.getLsbD 12
        c := inst.extractLsb' 6 6
        d := inst.extractLsb' 3 3
        j := inst.extractLsb' 0 3 } := by
  simp [decode, h]

/-- An A-instruction never writes memory and never triggers a jump. -/
theorem decode_a_no_write_no_jump (inst : BitVec 16) (h : inst.msb = false) :
    (decode inst).d = 0#3 ∧ (decode inst).j = 0#3 := by
  simp [decode, h]

/-- Bit-level equivalence: A-instruction `v` preserves bits [14:0] identically. -/
theorem decode_a_value_roundtrip (inst : BitVec 16) (h : inst.msb = false) :
    (0#1 ++ (decode inst).v) = inst := by
  simp only [decode, h, beq_self_eq_true, ↓reduceIte]
  bv_decide

end HackCpuFormal.Hack
