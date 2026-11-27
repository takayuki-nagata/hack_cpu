import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Types
import HackCpuFormal.Hack.Decode
import HackCpuFormal.Hack.Alu

namespace HackCpuFormal.Hack

/-- Evaluate Hack jump condition from `j` (MSB=j1=<0, mid=j2==0, LSB=j3=>0) and ALU flags. -/
def shouldJump (j : BitVec 3) (zr ng : Bool) : Bool :=
  (j.getLsbD 2 && ng) ||
  (j.getLsbD 1 && zr) ||
  (j.getLsbD 0 && !ng && !zr)

/-- Combinational outputs of the Hack CPU (`rtl/hack/cpu.vhd`). -/
def evalComb (s : HackState) (inp : HackInput) : HackOutput :=
  let dec := decode inp.instruction
  let yIn := if dec.a then inp.inM else s.aReg
  let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
  { outM     := aluRes.out
    writeM   := dec.d.getLsbD 0
    addressM := s.aReg.truncate 15
    pc       := s.pcReg.truncate 15 }

/-- Synchronous next-state transition of the Hack CPU on rising clock edge. -/
def step (s : HackState) (inp : HackInput) : HackState :=
  if inp.reset then
    { s with pcReg := 0#16 }
  else
    let dec := decode inp.instruction
    let yIn := if dec.a then inp.inM else s.aReg
    let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
    let aNext :=
      if !dec.i then
        0#1 ++ dec.v
      else if dec.d.getLsbD 2 then
        aluRes.out
      else
        s.aReg
    let dNext :=
      if dec.d.getLsbD 1 then
        aluRes.out
      else
        s.dReg
    let pcNext :=
      if shouldJump dec.j aluRes.zr aluRes.ng then
        s.aReg
      else
        s.pcReg + 1#16
    { aReg := aNext, dReg := dNext, pcReg := pcNext }

/-! ### Architectural Invariants & Theorems -/

/-- Reset clears `pcReg` to 0 while preserving `aReg` and `dReg`. -/
theorem step_reset_spec (s : HackState) (inp : HackInput) (h : inp.reset = true) :
    step s inp = { s with pcReg := 0#16 } := by
  simp [step, h]

/-- Executing an A-instruction loads `0 ++ v` into `A`, preserves `D`,
    deasserts `writeM`, and increments `PC` by 1. -/
theorem step_a_instr_spec (s : HackState) (inp : HackInput)
    (hres : inp.reset = false) (ha : inp.instruction.msb = false) :
    (step s inp).aReg = inp.instruction ∧
    (step s inp).aReg.msb = false ∧
    (step s inp).dReg = s.dReg ∧
    (step s inp).pcReg = s.pcReg + 1#16 ∧
    (evalComb s inp).writeM = false := by
  have hrt : (0#1 ++ inp.instruction.truncate 15) = inp.instruction := by bv_decide
  simp [step, evalComb, decode, shouldJump, hres, ha, hrt]

/-! ### Complete 8-way Jump Condition Equivalence with Signed 16-bit Arithmetic -/

theorem jump_null (v : BitVec 16) :
    shouldJump 0b000#3 (v == 0#16) v.msb = false := by
  simp only [shouldJump]; bv_decide

theorem jump_jgt (v : BitVec 16) :
    shouldJump 0b001#3 (v == 0#16) v.msb = BitVec.slt 0#16 v := by
  simp only [shouldJump]; bv_decide

theorem jump_jeq (v : BitVec 16) :
    shouldJump 0b010#3 (v == 0#16) v.msb = (v == 0#16) := by
  simp only [shouldJump]; bv_decide

theorem jump_jge (v : BitVec 16) :
    shouldJump 0b011#3 (v == 0#16) v.msb = BitVec.sle 0#16 v := by
  simp only [shouldJump]; bv_decide

theorem jump_jlt (v : BitVec 16) :
    shouldJump 0b100#3 (v == 0#16) v.msb = BitVec.slt v 0#16 := by
  simp only [shouldJump]; bv_decide

theorem jump_jne (v : BitVec 16) :
    shouldJump 0b101#3 (v == 0#16) v.msb = (v != 0#16) := by
  simp only [shouldJump]; bv_decide

theorem jump_jle (v : BitVec 16) :
    shouldJump 0b110#3 (v == 0#16) v.msb = BitVec.sle v 0#16 := by
  simp only [shouldJump]; bv_decide

theorem jump_jmp (v : BitVec 16) :
    shouldJump 0b111#3 (v == 0#16) v.msb = true := by
  simp only [shouldJump]; bv_decide

/-- C-instruction destination bits `d1/d2/d3` independently control `A`, `D`, and `writeM`
    (including simultaneous writes such as `AD=...` and `AMD=...`). -/
theorem step_c_dest_spec (s : HackState) (inp : HackInput)
    (hres : inp.reset = false) (hc : inp.instruction.msb = true) :
    let out := (evalComb s inp).outM
    let dec := decode inp.instruction
    (step s inp).aReg = (if dec.d.getLsbD 2 then out else s.aReg) ∧
    (step s inp).dReg = (if dec.d.getLsbD 1 then out else s.dReg) ∧
    (evalComb s inp).writeM = dec.d.getLsbD 0 := by
  simp [step, evalComb, decode, hres, hc]

end HackCpuFormal.Hack
