import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Decode

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i

structure ModeDetState where
  modeLatched : Bool := false
  riscvFlag   : Bool := false
  deriving Repr, BEq, DecidableEq

/-- Detect whether the first fetched instruction at reset is a 32-bit RISC-V instruction,
    matching `rtl/unified/auto_mode_detector.vhd`. -/
def isRiscvFirstInstr (instr : BitVec 32) : Bool :=
  let low2 := instr.extractLsb' 0 2
  let op   := instr.extractLsb' 0 7
  low2 == 0b11#2 &&
  (op == OPCODE_R_TYPE || op == OPCODE_I_TYPE ||
   op == OPCODE_LOAD   || op == OPCODE_STORE  ||
   op == OPCODE_BRANCH || op == OPCODE_JAL    ||
   op == OPCODE_JALR   || op == OPCODE_LUI    ||
   op == OPCODE_AUIPC)

def evalModeDet (s : ModeDetState) (firstInstr : BitVec 32) : Bool :=
  if s.modeLatched then s.riscvFlag else isRiscvFirstInstr firstInstr

def stepModeDet (s : ModeDetState) (reset : Bool) (firstInstr : BitVec 32) : ModeDetState :=
  if reset then
    { modeLatched := false, riscvFlag := false }
  else if !s.modeLatched then
    { modeLatched := true, riscvFlag := isRiscvFirstInstr firstInstr }
  else
    s

/-! ### Auto Mode Detector Invariants -/

/-- Reset always unlatches the mode detector. -/
theorem modeDet_reset_unlatches (s : ModeDetState) (instr : BitVec 32) :
    stepModeDet s true instr = { modeLatched := false, riscvFlag := false } := by
  simp [stepModeDet]

/-- After one non-reset cycle, the execution mode is permanently latched until reset. -/
theorem modeDet_latches_after_one_cycle (s : ModeDetState) (instr : BitVec 32) :
    (stepModeDet s false instr).modeLatched = true := by
  cases s with
  | mk latched flag => cases latched <;> simp [stepModeDet]

/-- Once latched, subsequent instructions cannot alter the detected mode while `reset = false`. -/
theorem modeDet_invariant_once_latched (s : ModeDetState) (instr : BitVec 32)
    (h : s.modeLatched = true) :
    evalModeDet s instr = s.riscvFlag ∧ stepModeDet s false instr = s := by
  simp [evalModeDet, stepModeDet, h]

end HackCpuFormal.Unified
