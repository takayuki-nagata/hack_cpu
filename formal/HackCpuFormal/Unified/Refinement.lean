import Std.Tactic.BVDecide
import HackCpuFormal.Unified.Cpu

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-- Project a `UnifiedState` in Hack mode to a standalone 16-bit `HackState` (`A = x1[15:0]`, `D = x2[15:0]`, `PC = pc[16:1]`). -/
def projHackState (s : UnifiedState) : HackState :=
  { aReg  := (s.rv.regs.read 1#5).truncate 16
    dReg  := (s.rv.regs.read 2#5).truncate 16
    pcReg := (s.rv.pc >>> 1).truncate 16 }

/-- **Refinement Theorem 1 (RISC-V Mode)**:
    When `unified_cpu` is latched in RISC-V mode, its combinational outputs and
    next architectural state (`rv`) identically match the standalone `Rv32i` specification. -/
theorem unified_rv32i_refines_standalone (s : UnifiedState) (inp : UnifiedInput)
    (hLatched : s.modeDet.latched = some .rv32i)
    (hNoReset : inp.reset = false) :
    let uOut := Unified.evalComb s inp
    let rOut := Rv32i.evalComb s.rv (toRv32iInput inp)
    uOut.activeMode = true ∧
    uOut.pcOut = rOut.pcOut ∧
    uOut.dataAddr = rOut.dataAddr ∧
    uOut.dataOut = rOut.dataOut ∧
    uOut.memWrite = rOut.memWrite ∧
    uOut.memWstrb = rOut.memWstrb ∧
    (Unified.step s inp).rv = Rv32i.step s.rv (toRv32iInput inp) := by
  simp [Unified.evalComb, Unified.step, evalMode, toRv32iInput, hLatched, hNoReset]

end HackCpuFormal.Unified
