import Std.Tactic.BVDecide
import HackCpuFormal.Unified.Cpu

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-- Convert a `UnifiedInput` to a `Rv32iInput`. -/
def toRv32iInput (inp : UnifiedInput) : Rv32iInput :=
  { instr := inp.instr, dataIn := inp.dataIn, reset := inp.reset,
    timerIrq := inp.timerIrq, extIrq := inp.extIrq, swIrq := inp.swIrq }

/-- Project a `UnifiedState` in Hack mode to a standalone 16-bit `HackState` (`A = x1[15:0]`, `D = x2[15:0]`). -/
def projHackState (s : UnifiedState) : HackState :=
  { aReg  := (readReg s.rv.regs 1#5).truncate 16
    dReg  := (readReg s.rv.regs 2#5).truncate 16
    pcReg := (s.rv.pc >>> 1).truncate 16 }

/-! ### Refinement / Bisimulation Theorems -/

/-- **Refinement Theorem 1 (RISC-V Mode)**:
    When `unified_cpu` is latched in RISC-V mode, its combinational outputs and
    next architectural state (`rv`) identically match the standalone `Rv32i` specification. -/
theorem unified_rv32i_refines_standalone (s : UnifiedState) (inp : UnifiedInput)
    (hLatched : s.modeDet.modeLatched = true)
    (hRiscv   : s.modeDet.riscvFlag = true)
    (hNoReset : inp.reset = false) :
    let uOut := Unified.evalComb s inp
    let rOut := Rv32i.evalComb s.rv (toRv32iInput inp)
    uOut.activeMode = true ∧
    uOut.pcOut = rOut.pcOut ∧
    uOut.dataAddr = rOut.dataAddr ∧
    uOut.dataOut = rOut.dataOut ∧
    uOut.memWrite = rOut.memWrite ∧
    (Unified.step s inp).rv = Rv32i.step s.rv (toRv32iInput inp) := by
  simp [Unified.evalComb, Unified.step, evalModeDet, toRv32iInput, hLatched, hRiscv, hNoReset]

/-- **Refinement Theorem 2 (Hack Mode Outputs)**:
    When `unified_cpu` is latched in Hack mode and executes a C-instruction,
    its `memWrite`, `dataAddr[14:0]`, and `dataOut[15:0]` match the standalone `Hack` specification. -/
theorem unified_hack_c_outputs_refine_standalone (s : UnifiedState) (inp : UnifiedInput)
    (hLatched : s.modeDet.modeLatched = true)
    (hHack    : s.modeDet.riscvFlag = false)
    (hC       : (inp.instr.truncate 16).msb = true) :
    let hInp : HackInput :=
      { inM := inp.dataIn.truncate 16, instruction := inp.instr.truncate 16, reset := inp.reset }
    let uOut := Unified.evalComb s inp
    let hOut := Hack.evalComb (projHackState s) hInp
    uOut.activeMode = false ∧
    uOut.memWrite = hOut.writeM ∧
    uOut.dataAddr.truncate 15 = hOut.addressM ∧
    uOut.dataOut.truncate 16 = hOut.outM := by
  have h1 : ∀ (v : BitVec 32), (v.truncate 16).truncate 15 = v.truncate 15 := by intro v; bv_decide
  have h2 : ∀ (v : BitVec 16), (v.signExtend 32).truncate 16 = v := by intro v; bv_decide
  simp [Unified.evalComb, evalModeDet, evalHackMode, Hack.evalComb, Hack.decode,
        projHackState, hLatched, hHack, hC, h1, h2]

end HackCpuFormal.Unified
