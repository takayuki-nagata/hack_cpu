import Std.Tactic.BVDecide
import HackCpuFormal.Unified.Cpu

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-- Project a `UnifiedState` in Hack mode to a standalone 16-bit `HackState`
    (`A = x1[15:0]`, `D = x2[15:0]`, `PC = pc[16:1]`). -/
def projHackState (s : UnifiedState) : HackState :=
  { aReg  := (s.rv.regs.read 1#5).truncate 16
    dReg  := (s.rv.regs.read 2#5).truncate 16
    pcReg := (s.rv.pc >>> 1).truncate 16 }

/-- Architectural invariant in Hack mode: the 32-bit byte `PC` is always 2-byte aligned (`pc[0] = 0`). -/
def HackPcAligned (s : UnifiedState) : Prop :=
  s.rv.pc.getLsbD 0 = false

/-! ### 1. Hack-to-RV32I 32-Bit Micro-Op Translation Soundness (`bv_decide`) -/

/-- Helper: evaluate the 32-bit micro-op ALU stage of `translateHack` on 32-bit operands `(regD, hackY)`
    for any C-instruction (`instr16.msb = true`), returning the sign-extended 32-bit result. -/
def evalCInstrMicroOp32 (regD hackY : BitVec 32) (instr16 : BitVec 16) : BitVec 32 :=
  let uop := translateHack instr16
  let opA :=
    match uop.opASel with
    | .operandY => hackY
    | .zero     => 0#32
    | .regD     => regD
  let opB :=
    match uop.opBSel with
    | .imm      => uop.imm
    | .regD     => regD
    | .operandY => hackY
  let aluRes32 := (rv32iAlu opA opB uop.aluOp.toBits).result
  (aluRes32.truncate 16).signExtend 32

/-- **Micro-Op Translation Soundness Theorem**:
    For all 18 canonical Hack `Comp` operations (`op : Hack.Comp`), any C-instruction with
    `c = op.toBits`, and ANY 32-bit register/memory values `regD, hackY : BitVec 32`
    (regardless of upper bits `[31:16]`), the 32-bit RV32I ALU micro-op execution produces
    the exact same 16-bit result (sign-extended to 32 bits) as the standalone 16-bit `Hack.alu`. -/
theorem translateHack_comp_sound (op : Hack.Comp) (regD hackY : BitVec 32)
    (instr16 : BitVec 16) (hmsb : instr16.msb = true)
    (hc : instr16.extractLsb' 6 6 = op.toBits) :
    let res32 := evalCInstrMicroOp32 regD hackY instr16
    let alu16 := Hack.alu (regD.truncate 16) (hackY.truncate 16) (Hack.AluCtrl.ofBitVec op.toBits)
    res32 = alu16.out.signExtend 32 ∧
    res32.truncate 16 = alu16.out ∧
    (res32.truncate 16 == 0#16) = alu16.zr ∧
    (res32.truncate 16).msb = alu16.ng := by
  revert hc
  cases op <;> (
    intro hc
    simp only [Comp.toBits] at hc ⊢
    simp [evalCInstrMicroOp32, translateHack, hmsb, hc,
          AluOp.toBits, rv32iAlu, Hack.alu, Hack.AluCtrl.ofBitVec, Hack.AluCtrl.ofBits,
          ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU, ALU_XOR,
          ALU_SRL, ALU_SRA, ALU_OR, ALU_AND, ALU_COPY_B, ALU_COPY_A]
  )
  all_goals bv_decide

/-- Version of `translateHack_comp_sound` parameterized by `isStandardComp (instr16.extractLsb' 6 6) = true`. -/
theorem translateHack_standard_c_sound (regD hackY : BitVec 32)
    (instr16 : BitVec 16) (hmsb : instr16.msb = true)
    (hstd : Hack.isStandardComp (instr16.extractLsb' 6 6) = true) :
    let cCode := instr16.extractLsb' 6 6
    let res32 := evalCInstrMicroOp32 regD hackY instr16
    let alu16 := Hack.alu (regD.truncate 16) (hackY.truncate 16) (Hack.AluCtrl.ofBitVec cCode)
    res32 = alu16.out.signExtend 32 ∧
    res32.truncate 16 = alu16.out ∧
    (res32.truncate 16 == 0#16) = alu16.zr ∧
    (res32.truncate 16).msb = alu16.ng := by
  unfold Hack.isStandardComp at hstd
  cases hcomp : Hack.Comp.ofBits? (instr16.extractLsb' 6 6) with
  | none => simp [hcomp] at hstd
  | some op =>
    have hc : instr16.extractLsb' 6 6 = op.toBits :=
      (Hack.Comp.toBits_ofBits? _ op hcomp).symm
    have h := translateHack_comp_sound op regD hackY instr16 hmsb hc
    simpa [hc] using h

/-! ### 2. RV32I Mode Single-Step & Multi-Step Bisimulation Theorems -/

/-- **Refinement Theorem 1 (RV32I Mode — Unified Cycle-0 & Latched Bisimulation)**:
    Whenever `evalMode s.modeDet inp.instr = .rv32i` (covering both the first cycle after reset
    when `isRiscvFirstInstr inp.instr = true` and all subsequent cycles when latched in `.rv32i`)
    and `inp.reset = false`, `Unified.evalComb` and `(Unified.step s inp).rv` identically match
    the standalone `Rv32i` specification, and `modeDet` latches `some .rv32i`. -/
theorem unified_rv32i_step_bisim (s : UnifiedState) (inp : UnifiedInput)
    (hMode    : evalMode s.modeDet inp.instr = .rv32i)
    (hNoReset : inp.reset = false) :
    let uOut := Unified.evalComb s inp
    let rOut := Rv32i.evalComb s.rv (toRv32iInput inp)
    uOut.activeMode = true ∧
    uOut.pcOut = rOut.pcOut ∧
    uOut.dataAddr = rOut.dataAddr ∧
    uOut.dataOut = rOut.dataOut ∧
    uOut.memWrite = rOut.memWrite ∧
    uOut.memWstrb = rOut.memWstrb ∧
    (Unified.step s inp).rv = Rv32i.step s.rv (toRv32iInput inp) ∧
    (Unified.step s inp).modeDet = { latched := some .rv32i } := by
  simp [Unified.evalComb, Unified.step, stepModeDet, toRv32iInput, hMode, hNoReset]

/-- Corollary: when `s.modeDet.latched = some .rv32i` and `inp.reset = false`,
    `Unified` refines standalone `Rv32i` for any instruction `inp.instr`. -/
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
  have hm : evalMode s.modeDet inp.instr = .rv32i := by simp [evalMode, hLatched]
  have h := unified_rv32i_step_bisim s inp hm hNoReset
  exact ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1, h.2.2.2.2.2.2.1⟩

/-! ### 3. Hack Mode 2-Byte PC Alignment Invariant & Single-Step Bisimulation Theorems -/

private theorem bv_pc_plus2_lsb (pc : BitVec 32) (h : pc.getLsbD 0 = false) :
    (pc + 2#32).getLsbD 0 = false := by
  bv_decide

private theorem bv_pc_jump_lsb (a16 : BitVec 16) :
    (((a16.zeroExtend 32) <<< 1)).getLsbD 0 = false := by
  bv_decide

private theorem bv_pc_plus2_shr1 (pc : BitVec 32) (h : pc.getLsbD 0 = false) :
    ((pc + 2#32) >>> 1).truncate 16 = (pc >>> 1).truncate 16 + 1#16 := by
  bv_decide

private theorem bv_pc_jump_shr1 (a16 : BitVec 16) :
    ((((a16.zeroExtend 32) <<< 1)) >>> 1).truncate 16 = a16 := by
  bv_decide

private theorem bv_pc_shr1_trunc15 (pc : BitVec 32) :
    ((pc >>> 1).truncate 16).truncate 15 = (pc >>> 1).truncate 15 := by
  bv_decide

private theorem bv_trunc16_trunc15 (v : BitVec 32) :
    (v.truncate 16).truncate 15 = v.truncate 15 := by
  bv_decide

private theorem bv_a_zext_trunc16 (w16 : BitVec 16) (h : w16.msb = false) :
    ((w16.truncate 15).zeroExtend 32).truncate 16 = 0#1 ++ w16.truncate 15 := by
  bv_decide

/-- Initial reset state satisfies the 2-byte Hack PC alignment invariant (`0[0] = false`). -/
theorem unified_hack_pc_aligned_init :
    HackPcAligned {} := rfl

/-- Resetting `Unified` from any state establishes `HackPcAligned`. -/
theorem unified_hack_pc_aligned_after_reset (s : UnifiedState) (inp : UnifiedInput)
    (h : inp.reset = true) :
    HackPcAligned (Unified.step s inp) := by
  simp [Unified.step, h, HackPcAligned]

/-- **Refinement Theorem 2 (Hack Mode — Complete Output & State-Step Bisimulation)**:
    Whenever `evalMode s.modeDet inp.instr = .hack` (covering both cycle 0 after reset when
    `isHackEntryWord (inp.instr.truncate 16) = true` and all subsequent cycles latched in `.hack`),
    `HackPcAligned s` holds, `inp.reset = false`, and `inp.instr.truncate 16` is a valid Hack
    instruction (either an A-instruction or a C-instruction with one of the 18 standard `comp` codes):
    1. All combinational outputs (`activeMode`, `memWrite`, `memWstrb`, `dataAddr[14:0]`, `(pcOut >>> 1)[14:0]`,
       and `dataOut[15:0]` on C-instructions / memory writes) match standalone `Hack.evalComb`,
    2. The projected next architectural state `projHackState (Unified.step s inp)` **identically matches**
       `Hack.step (projHackState s) (toHackInput inp)`,
    3. The 2-byte PC alignment invariant `HackPcAligned (Unified.step s inp)` is preserved, and
    4. `modeDet` latches `some .hack`. -/
theorem unified_hack_step_bisim (s : UnifiedState) (inp : UnifiedInput)
    (hMode    : evalMode s.modeDet inp.instr = .hack)
    (hAlign   : HackPcAligned s)
    (hNoReset : inp.reset = false)
    (hValid   : (inp.instr.truncate 16).msb = false ∨
                Hack.isStandardComp ((inp.instr.truncate 16).extractLsb' 6 6) = true) :
    let uOut := Unified.evalComb s inp
    let hOut := Hack.evalComb (projHackState s) (toHackInput inp)
    uOut.activeMode = false ∧
    uOut.memWrite = hOut.writeM ∧
    uOut.memWstrb = (if hOut.writeM then 0b0011#4 else 0b0000#4) ∧
    uOut.dataAddr.truncate 15 = hOut.addressM ∧
    (uOut.pcOut >>> 1).truncate 15 = hOut.pc ∧
    ((inp.instr.truncate 16).msb = true → uOut.dataOut.truncate 16 = hOut.outM) ∧
    (hOut.writeM = true → uOut.dataOut.truncate 16 = hOut.outM) ∧
    projHackState (Unified.step s inp) = Hack.step (projHackState s) (toHackInput inp) ∧
    HackPcAligned (Unified.step s inp) ∧
    (Unified.step s inp).modeDet = { latched := some .hack } := by
  cases hmsb : (inp.instr.truncate 16).msb
  · -- Case 1: A-instruction (`(inp.instr.truncate 16).msb = false`)
    have ha16 : ((inp.instr.truncate 15).zeroExtend 32).truncate 16 = 0#1 ++ inp.instr.truncate 15 := by
      bv_decide
    have hpcInc := bv_pc_plus2_shr1 s.rv.pc hAlign
    have hpcLsb := bv_pc_plus2_lsb s.rv.pc hAlign
    have hReg12 :
        ∀ (rf : RegFile) (v1 v2 : BitVec 32),
          ((rf.write 1#5 v1).write 2#5 v2).read 1#5 = v1 ∧
          ((rf.write 1#5 v1).write 2#5 v2).read 2#5 = v2 := by
      intro rf v1 v2; exact ⟨rfl, rfl⟩
    have hEvalA :
        evalHackMicroOp s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn =
          ( s.rv.regs.read 1#5
          , (inp.instr.truncate 15).zeroExtend 32
          , false
          , (inp.instr.truncate 15).zeroExtend 32
          , s.rv.regs.read 2#5
          , s.rv.pc + 2#32 ) := by
      simp [evalHackMicroOp, translateHack, hmsb, AluOp.toBits, rv32iAlu,
            ALU_COPY_B, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU, ALU_XOR,
            ALU_SRL, ALU_SRA, ALU_OR, ALU_AND, Hack.shouldJump]
    simp only [Unified.evalComb, Unified.step, stepModeDet, hMode, hNoReset,
               Bool.false_eq_true, ↓reduceIte,
               hEvalA,
               Hack.evalComb, Hack.step, Hack.decode, hmsb, Hack.shouldJump, toHackInput, projHackState,
               HackPcAligned, bv_trunc16_trunc15,
               (hReg12 s.rv.regs _ _).1, (hReg12 s.rv.regs _ _).2]
    rw [ha16, hpcInc, hpcLsb]
    simp
  · -- Case 2: C-instruction (`(inp.instr.truncate 16).msb = true`)
    have hCStd : Hack.isStandardComp ((inp.instr.truncate 16).extractLsb' 6 6) = true := by
      rcases hValid with hA | hStd
      · rw [hmsb] at hA; cases hA
      · exact hStd
    let hackY := if (inp.instr.truncate 16).getLsbD 12 then inp.dataIn else s.rv.regs.read 1#5
    have hy16 : hackY.truncate 16 =
        (if (inp.instr.truncate 16).getLsbD 12 then inp.dataIn.truncate 16 else (s.rv.regs.read 1#5).truncate 16) := by
      dsimp [hackY]; split <;> rfl
    have hsound := translateHack_standard_c_sound (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16) hmsb hCStd
    rcases hsound with ⟨hRes32, hRes16, hZr, hNg⟩
    have hUopC : (translateHack (inp.instr.truncate 16)).isCInstr = true := by
      simp [translateHack, hmsb]
    have hUopMem : (translateHack (inp.instr.truncate 16)).useMem = (inp.instr.truncate 16).getLsbD 12 := by
      simp [translateHack, hmsb]
    have hUopWeA : (translateHack (inp.instr.truncate 16)).weRegA = ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 2 := by
      simp [translateHack, hmsb]
    have hUopWeD : (translateHack (inp.instr.truncate 16)).weRegD = ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 1 := by
      simp [translateHack, hmsb]
    have hUopWeM : (translateHack (inp.instr.truncate 16)).weMem = ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 0 := by
      simp [translateHack, hmsb]
    have hUopJmp : (translateHack (inp.instr.truncate 16)).jumpBits = (inp.instr.truncate 16).extractLsb' 0 3 := by
      simp [translateHack, hmsb]
    have hEvalEq :
        evalHackMicroOp s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn =
          ( s.rv.regs.read 1#5
          , evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)
          , ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 0
          , if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 2
            then evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)
            else s.rv.regs.read 1#5
          , if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 1
            then evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)
            else s.rv.regs.read 2#5
          , if Hack.shouldJump ((inp.instr.truncate 16).extractLsb' 0 3)
                 ((evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)).truncate 16 == 0#16)
                 ((evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)).truncate 16).msb
            then (((s.rv.regs.read 1#5).truncate 16).zeroExtend 32) <<< 1
            else s.rv.pc + 2#32 ) := by
      unfold evalHackMicroOp evalCInstrMicroOp32
      simp only [hUopC, hUopMem, hUopWeA, hUopWeD, hUopWeM, hUopJmp, ↓reduceIte]
      rfl
    have hWstrbNe : ∀ b : Bool, ((if b then 0b0011#4 else 0b0000#4) != 0b0000#4) = b := by
      intro b; cases b <;> rfl
    have hATrunc :
        (if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 2
         then evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)
         else s.rv.regs.read 1#5).truncate 16 =
        (if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 2
         then (Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).out
         else (s.rv.regs.read 1#5).truncate 16) := by
      split <;> simp [hRes16]
    have hDTrunc :
        (if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 1
         then evalCInstrMicroOp32 (s.rv.regs.read 2#5) hackY (inp.instr.truncate 16)
         else s.rv.regs.read 2#5).truncate 16 =
        (if ((inp.instr.truncate 16).extractLsb' 3 3).getLsbD 1
         then (Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).out
         else (s.rv.regs.read 2#5).truncate 16) := by
      split <;> simp [hRes16]
    have hPcProj :
        (((if Hack.shouldJump ((inp.instr.truncate 16).extractLsb' 0 3)
                ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                  (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).zr)
                ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                  (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).ng)
           then (((s.rv.regs.read 1#5).truncate 16).zeroExtend 32) <<< 1
           else s.rv.pc + 2#32) >>> 1).truncate 16) =
        (if Hack.shouldJump ((inp.instr.truncate 16).extractLsb' 0 3)
              ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).zr)
              ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).ng)
         then (s.rv.regs.read 1#5).truncate 16
         else (s.rv.pc >>> 1).truncate 16 + 1#16) := by
      split
      · exact bv_pc_jump_shr1 _
      · exact bv_pc_plus2_shr1 s.rv.pc hAlign
    have hPcAlignNext :
        (if Hack.shouldJump ((inp.instr.truncate 16).extractLsb' 0 3)
              ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).zr)
              ((Hack.alu ((s.rv.regs.read 2#5).truncate 16) (hackY.truncate 16)
                (Hack.AluCtrl.ofBitVec ((inp.instr.truncate 16).extractLsb' 6 6))).ng)
         then (((s.rv.regs.read 1#5).truncate 16).zeroExtend 32) <<< 1
         else s.rv.pc + 2#32).getLsbD 0 = false := by
      split
      · exact bv_pc_jump_lsb _
      · exact bv_pc_plus2_lsb s.rv.pc hAlign
    simp only [Unified.evalComb, Unified.step, stepModeDet, hMode, hNoReset,
               Bool.false_eq_true, ↓reduceIte,
               hEvalEq, hZr, hNg, hWstrbNe,
               Hack.evalComb, Hack.step, Hack.decode, hmsb, toHackInput, projHackState,
               HackPcAligned, bv_trunc16_trunc15]
    have hReg12 :
        ∀ (rf : RegFile) (v1 v2 : BitVec 32),
          ((rf.write 1#5 v1).write 2#5 v2).read 1#5 = v1 ∧
          ((rf.write 1#5 v1).write 2#5 v2).read 2#5 = v2 := by
      intro rf v1 v2; exact ⟨rfl, rfl⟩
    rw [(hReg12 s.rv.regs _ _).1, (hReg12 s.rv.regs _ _).2]
    rw [hATrunc, hDTrunc, hPcProj, hPcAlignNext]
    simp only [hy16] at hRes16 ⊢
    simp [hRes16]

/-- Corollary: `unified_hack_c_outputs_refine_standalone` for any C-instruction with a standard `comp`. -/
theorem unified_hack_c_outputs_refine_standalone (s : UnifiedState) (inp : UnifiedInput)
    (hLatched : s.modeDet.latched = some .hack)
    (hNoReset : inp.reset = false)
    (hC       : (inp.instr.truncate 16).msb = true)
    (hStd     : Hack.isStandardComp ((inp.instr.truncate 16).extractLsb' 6 6) = true) :
    let uOut := Unified.evalComb s inp
    let hOut := Hack.evalComb (projHackState s) (toHackInput inp)
    uOut.activeMode = false ∧
    uOut.memWrite = hOut.writeM ∧
    uOut.dataAddr.truncate 15 = hOut.addressM ∧
    uOut.dataOut.truncate 16 = hOut.outM := by
  let sAligned : UnifiedState := { s with rv := { s.rv with pc := s.rv.pc &&& 0xFFFFFFFE#32 } }
  have hMode : evalMode sAligned.modeDet inp.instr = .hack := by simp [sAligned, evalMode, hLatched]
  have hAlign : HackPcAligned sAligned := by simp only [HackPcAligned, sAligned]; bv_decide
  have h := unified_hack_step_bisim sAligned inp hMode hAlign hNoReset (Or.inr hStd)
  have hCombEq : (Unified.evalComb s inp).activeMode = (Unified.evalComb sAligned inp).activeMode ∧
                 (Unified.evalComb s inp).memWrite = (Unified.evalComb sAligned inp).memWrite ∧
                 (Unified.evalComb s inp).dataAddr = (Unified.evalComb sAligned inp).dataAddr ∧
                 (Unified.evalComb s inp).dataOut = (Unified.evalComb sAligned inp).dataOut := by
    simp [Unified.evalComb, evalMode, hLatched, sAligned, evalHackMicroOp]
  have hHackEq : (Hack.evalComb (projHackState s) (toHackInput inp)).writeM =
                   (Hack.evalComb (projHackState sAligned) (toHackInput inp)).writeM ∧
                 (Hack.evalComb (projHackState s) (toHackInput inp)).addressM =
                   (Hack.evalComb (projHackState sAligned) (toHackInput inp)).addressM ∧
                 (Hack.evalComb (projHackState s) (toHackInput inp)).outM =
                   (Hack.evalComb (projHackState sAligned) (toHackInput inp)).outM := by
    simp [Hack.evalComb, projHackState, sAligned]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [hCombEq.1]; exact h.1
  · rw [hCombEq.2.1, hHackEq.1]; exact h.2.1
  · rw [hCombEq.2.2.1, hHackEq.2.1]; exact h.2.2.2.1
  · rw [hCombEq.2.2.2, hHackEq.2.2]; exact h.2.2.2.2.2.1 hC

/-! ### 4. Mode Isolation, Register/CSR/Interrupt Non-Interference, and Reset Erasure -/

/-- **Mode Isolation & Non-Interference in Hack Mode**:
    While executing in `.hack` mode (`reset = false`), `Unified` never alters `x0`,
    never alters upper RV32I registers `x3..x31`, never alters Machine-Mode `csrs`,
    and is completely unaffected by external interrupt lines (`timerIrq`, `extIrq`, `swIrq`). -/
theorem unified_hack_mode_isolation (s : UnifiedState) (inp : UnifiedInput)
    (hMode    : evalMode s.modeDet inp.instr = .hack)
    (hNoReset : inp.reset = false) :
    let s' := Unified.step s inp
    s'.rv.csrs = s.rv.csrs ∧
    s'.rv.regs.read 0#5 = 0#32 ∧
    (∀ r : BitVec 5, r ≠ 1#5 → r ≠ 2#5 → s'.rv.regs.read r = s.rv.regs.read r) ∧
    (∀ t e sw : Bool,
      Unified.evalComb s { inp with timerIrq := t, extIrq := e, swIrq := sw } = Unified.evalComb s inp ∧
      Unified.step s { inp with timerIrq := t, extIrq := e, swIrq := sw } = Unified.step s inp) := by
  refine ⟨?_, rfl, ?_, ?_⟩
  · simp [Unified.step, hMode, hNoReset]
  · intro r hr1 hr2
    simp [Unified.step, hMode, hNoReset, RegFile.read_write_ne, hr1, hr2]
  · intro t e sw
    simp [Unified.evalComb, Unified.step, hMode, hNoReset]

/-- **Mode Switch State Erasure on Reset**:
    Asserting `reset = true` clears the mode latch (`latched = none`), zeroes `PC`, all 32
    general-purpose registers, and all CSRs, and deasserts `memWrite` and `memWstrb`.
    No architectural state from one ISA mode can leak across a reset boundary into the other mode. -/
theorem unified_reset_state_erasure (s : UnifiedState) (inp : UnifiedInput)
    (hReset : inp.reset = true) :
    Unified.step s inp = { modeDet := { latched := none }, rv := {} } ∧
    (Unified.evalComb s inp).memWrite = false ∧
    (Unified.evalComb s inp).memWstrb = 0#4 := by
  refine ⟨?_, ?_, ?_⟩
  · simp [Unified.step, stepModeDet, hReset]
  · cases hm : evalMode s.modeDet inp.instr <;>
      simp [Unified.evalComb, Rv32i.evalComb, toRv32iInput, hm, hReset]
  · cases hm : evalMode s.modeDet inp.instr <;>
      simp [Unified.evalComb, Rv32i.evalComb, toRv32iInput, hm, hReset]

/-! ### 5. Closed Machine-Level Whole-Program Execution Bisimulation (ROM + RAM) -/

/-- Single-cycle machine-level bisimulation step in `.rv32i` mode. -/
theorem unified_stepMachine_rv32i (rom : Rv32i.Rom) (m : Unified.Machine)
    (t e s : Bool)
    (hMode : evalMode m.cpu.modeDet (embedRv32iRom rom m.cpu.rv.pc) = .rv32i) :
    let u' := Unified.stepMachine (embedRv32iRom rom) m t e s
    let r' := Rv32i.stepMachine rom { cpu := m.cpu.rv, mem := m.rvMem } t e s
    u'.cpu.rv = r'.cpu ∧
    u'.rvMem = r'.mem ∧
    u'.hackRam = m.hackRam ∧
    u'.cpu.modeDet = { latched := some .rv32i } := by
  have hMode' : evalMode m.cpu.modeDet (rom (Rv32i.wordIndex m.cpu.rv.pc)) = .rv32i := hMode
  simp [Unified.stepMachine, Rv32i.stepMachine, embedRv32iRom,
        Unified.evalComb, Unified.step, stepModeDet, toRv32iInput, hMode']

/-- Multi-cycle machine-level bisimulation in latched `.rv32i` mode. -/
theorem unified_runMachine_rv32i_latched (rom : Rv32i.Rom) (n : Nat) (m : Unified.Machine)
    (hLatched : m.cpu.modeDet = { latched := some .rv32i }) :
    let uFinal := Unified.runMachine (embedRv32iRom rom) n m
    let rFinal := Rv32i.runMachine rom n { cpu := m.cpu.rv, mem := m.rvMem }
    uFinal.cpu.rv = rFinal.cpu ∧
    uFinal.rvMem = rFinal.mem ∧
    uFinal.hackRam = m.hackRam ∧
    uFinal.cpu.modeDet = { latched := some .rv32i } := by
  induction n generalizing m with
  | zero => simp [Unified.runMachine, Rv32i.runMachine, hLatched]
  | succ k ih =>
    have hMode : evalMode m.cpu.modeDet (embedRv32iRom rom m.cpu.rv.pc) = .rv32i := by
      simp [evalMode, hLatched]
    have hstep := unified_stepMachine_rv32i rom m false false false hMode
    rcases hstep with ⟨hCpu, hMem, hRam, hLat'⟩
    have ih' := ih (Unified.stepMachine (embedRv32iRom rom) m) hLat'
    have hStEq :
        ({ cpu := (Unified.stepMachine (embedRv32iRom rom) m).cpu.rv
           mem := (Unified.stepMachine (embedRv32iRom rom) m).rvMem } : Rv32i.Machine) =
        Rv32i.stepMachine rom { cpu := m.cpu.rv, mem := m.rvMem } := by
      cases h : Rv32i.stepMachine rom { cpu := m.cpu.rv, mem := m.rvMem }
      simp_all
    dsimp only [] at ih'
    rw [hStEq] at ih'
    simp only [Unified.runMachine, Rv32i.runMachine]
    exact ⟨ih'.1, ih'.2.1, ih'.2.2.1.trans hRam, ih'.2.2.2⟩

/-- **End-to-End Whole-Program RV32I Machine Bisimulation Theorem**:
    For any RV32I ROM `rom : Rv32i.Rom` whose entry instruction at word 0 (`PC = 0`) satisfies
    `isRiscvFirstInstr (rom 0#30) = true`, any initial 32-bit memory `mem0`, any Hack RAM `ram0`,
    and any cycle count `n : Nat`, executing `Unified.runMachine` from reset produces the exact
    same RV32I CPU state and 32-bit memory contents as standalone `Rv32i.runMachine`, while
    leaving `hackRam` completely untouched. -/
theorem unified_runs_rv32i_rom_identically (rom : Rv32i.Rom)
    (mem0 : Rv32i.Mem) (ram0 : Hack.Ram) (n : Nat)
    (hEntry : isRiscvFirstInstr (rom 0#30) = true) :
    let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
    let uFinal := Unified.runMachine (embedRv32iRom rom) n m0
    let rFinal := Rv32i.runMachine rom n { cpu := {}, mem := mem0 }
    uFinal.cpu.rv = rFinal.cpu ∧
    uFinal.rvMem = rFinal.mem ∧
    uFinal.hackRam = ram0 := by
  cases n with
  | zero => simp [Unified.runMachine, Rv32i.runMachine]
  | succ k =>
    let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
    have hIdx0 : Rv32i.wordIndex ({} : UnifiedState).rv.pc = 0#30 := by decide
    have hMode0 : evalMode m0.cpu.modeDet (embedRv32iRom rom m0.cpu.rv.pc) = .rv32i := by
      simp [m0, evalMode, detectFirstInstr, embedRv32iRom, hIdx0, hEntry]
    have hstep0 := unified_stepMachine_rv32i rom m0 false false false hMode0
    rcases hstep0 with ⟨hCpu0, hMem0, hRam0, hLat1⟩
    have hrun := unified_runMachine_rv32i_latched rom k (Unified.stepMachine (embedRv32iRom rom) m0) hLat1
    have hStEq :
        ({ cpu := (Unified.stepMachine (embedRv32iRom rom) m0).cpu.rv
           mem := (Unified.stepMachine (embedRv32iRom rom) m0).rvMem } : Rv32i.Machine) =
        Rv32i.stepMachine rom { cpu := {}, mem := mem0 } := by
      cases h : Rv32i.stepMachine rom { cpu := {}, mem := mem0 }
      simp_all [m0]
    dsimp only [] at hrun
    rw [hStEq] at hrun
    simp only [Unified.runMachine, Rv32i.runMachine]
    exact ⟨hrun.1, hrun.2.1, hrun.2.2.1.trans hRam0⟩

/-- Multi-cycle IRQ-aware machine-level bisimulation in latched `.rv32i` mode (RE-07). -/
theorem unified_runMachineWithIrqs_rv32i_latched (rom : Rv32i.Rom)
    (irqs : List (Bool × Bool × Bool)) (m : Unified.Machine)
    (hLatched : m.cpu.modeDet = { latched := some .rv32i }) :
    let uFinal := Unified.runMachineWithIrqs (embedRv32iRom rom) irqs m
    let rFinal := Rv32i.runMachineWithIrqs rom irqs { cpu := m.cpu.rv, mem := m.rvMem }
    uFinal.cpu.rv = rFinal.cpu ∧
    uFinal.rvMem = rFinal.mem ∧
    uFinal.hackRam = m.hackRam ∧
    uFinal.cpu.modeDet = { latched := some .rv32i } := by
  induction irqs generalizing m with
  | nil => simp [Unified.runMachineWithIrqs, Rv32i.runMachineWithIrqs, hLatched]
  | cons hd tl ih =>
    rcases hd with ⟨t, e, s⟩
    have hMode : evalMode m.cpu.modeDet (embedRv32iRom rom m.cpu.rv.pc) = .rv32i := by
      simp [evalMode, hLatched]
    have hstep := unified_stepMachine_rv32i rom m t e s hMode
    rcases hstep with ⟨hCpu, hMem, hRam, hLat'⟩
    have ih' := ih (Unified.stepMachine (embedRv32iRom rom) m t e s) hLat'
    have hStEq :
        ({ cpu := (Unified.stepMachine (embedRv32iRom rom) m t e s).cpu.rv
           mem := (Unified.stepMachine (embedRv32iRom rom) m t e s).rvMem } : Rv32i.Machine) =
        Rv32i.stepMachine rom { cpu := m.cpu.rv, mem := m.rvMem } t e s := by
      cases h : Rv32i.stepMachine rom { cpu := m.cpu.rv, mem := m.rvMem } t e s
      simp_all
    dsimp only [] at ih'
    rw [hStEq] at ih'
    simp only [Unified.runMachineWithIrqs, Rv32i.runMachineWithIrqs]
    exact ⟨ih'.1, ih'.2.1, ih'.2.2.1.trans hRam, ih'.2.2.2⟩

/-- **End-to-End IRQ-Aware RV32I Whole-Program Bisimulation Theorem (RE-07)**:
    For any RV32I ROM `rom` whose entry instruction at `PC = 0` satisfies `isRiscvFirstInstr (rom 0#30) = true`,
    and any per-cycle external interrupt trace `irqs : List (Bool × Bool × Bool)`,
    executing `Unified.runMachineWithIrqs` from reset produces the exact same RV32I CPU state
    and 32-bit memory contents as standalone `Rv32i.runMachineWithIrqs`, while leaving `hackRam` untouched. -/
theorem unified_runs_rv32i_rom_with_irqs (rom : Rv32i.Rom)
    (mem0 : Rv32i.Mem) (ram0 : Hack.Ram) (irqs : List (Bool × Bool × Bool))
    (hEntry : isRiscvFirstInstr (rom 0#30) = true) :
    let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
    let uFinal := Unified.runMachineWithIrqs (embedRv32iRom rom) irqs m0
    let rFinal := Rv32i.runMachineWithIrqs rom irqs { cpu := {}, mem := mem0 }
    uFinal.cpu.rv = rFinal.cpu ∧
    uFinal.rvMem = rFinal.mem ∧
    uFinal.hackRam = ram0 := by
  cases irqs with
  | nil => simp [Unified.runMachineWithIrqs, Rv32i.runMachineWithIrqs]
  | cons hd tl =>
    rcases hd with ⟨t, e, s⟩
    let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
    have hIdx0 : Rv32i.wordIndex ({} : UnifiedState).rv.pc = 0#30 := by decide
    have hMode0 : evalMode m0.cpu.modeDet (embedRv32iRom rom m0.cpu.rv.pc) = .rv32i := by
      simp [m0, evalMode, detectFirstInstr, embedRv32iRom, hIdx0, hEntry]
    have hstep0 := unified_stepMachine_rv32i rom m0 t e s hMode0
    rcases hstep0 with ⟨hCpu0, hMem0, hRam0, hLat1⟩
    have hrun := unified_runMachineWithIrqs_rv32i_latched rom tl
                   (Unified.stepMachine (embedRv32iRom rom) m0 t e s) hLat1
    have hStEq :
        ({ cpu := (Unified.stepMachine (embedRv32iRom rom) m0 t e s).cpu.rv
           mem := (Unified.stepMachine (embedRv32iRom rom) m0 t e s).rvMem } : Rv32i.Machine) =
        Rv32i.stepMachine rom { cpu := {}, mem := mem0 } t e s := by
      cases h : Rv32i.stepMachine rom { cpu := {}, mem := mem0 } t e s
      simp_all [m0]
    dsimp only [] at hrun
    rw [hStEq] at hrun
    simp only [Unified.runMachineWithIrqs, Rv32i.runMachineWithIrqs]
    exact ⟨hrun.1, hrun.2.1, hrun.2.2.1.trans hRam0⟩

/-- Single-cycle machine-level bisimulation step in `.hack` mode. -/
theorem unified_stepMachine_hack (rom : Hack.Rom) (m : Unified.Machine)
    (t e s : Bool)
    (hMode  : evalMode m.cpu.modeDet (embedHackRom rom m.cpu.rv.pc) = .hack)
    (hAlign : HackPcAligned m.cpu)
    (hValid : ∀ pc : BitVec 16,
                (Hack.fetchRom rom pc).msb = false ∨
                Hack.isStandardComp ((Hack.fetchRom rom pc).extractLsb' 6 6) = true) :
    let u' := Unified.stepMachine (embedHackRom rom) m t e s
    let h' := Hack.stepMachine rom { cpu := projHackState m.cpu, ram := m.hackRam }
    projHackState u'.cpu = h'.cpu ∧
    u'.hackRam = h'.ram ∧
    u'.rvMem = m.rvMem ∧
    HackPcAligned u'.cpu ∧
    u'.cpu.modeDet = { latched := some .hack } := by
  let a15 := (m.cpu.rv.regs.read 1#5).truncate 15
  let instr32 := embedHackRom rom m.cpu.rv.pc
  let inp : UnifiedInput :=
    { instr := instr32
      dataIn := (m.hackRam a15).zeroExtend 32
      reset := false
      timerIrq := t, extIrq := e, swIrq := s }
  have hInstrTrunc : inp.instr.truncate 16 = Hack.fetchRom rom ((m.cpu.rv.pc >>> 1).truncate 16) := by
    simp only [inp, instr32, embedHackRom]
    bv_decide
  have hDataTrunc : inp.dataIn.truncate 16 = m.hackRam a15 := by
    simp only [inp]
    bv_decide
  have hToHackInp :
      ({ inM := m.hackRam ((projHackState m.cpu).aReg.truncate 15)
         instruction := Hack.fetchRom rom (projHackState m.cpu).pcReg
         reset := false } : HackInput) = toHackInput inp := by
    dsimp only [toHackInput, projHackState]
    rw [hInstrTrunc, hDataTrunc, bv_trunc16_trunc15]
  have hValStep : (inp.instr.truncate 16).msb = false ∨
                  Hack.isStandardComp ((inp.instr.truncate 16).extractLsb' 6 6) = true := by
    rw [hInstrTrunc]
    exact hValid ((m.cpu.rv.pc >>> 1).truncate 16)
  have hbisim := unified_hack_step_bisim m.cpu inp hMode hAlign rfl hValStep
  rcases hbisim with ⟨_, hWm, _, hAddr, _, _, hOutOnW, hStepCpu, hAlign', hLat'⟩
  have hUStep :
      Unified.stepMachine (embedHackRom rom) m t e s =
        { cpu := Unified.step m.cpu inp
          rvMem := m.rvMem
          hackRam := if (Unified.evalComb m.cpu inp).memWrite
                     then Hack.updateRam m.hackRam ((Unified.evalComb m.cpu inp).dataAddr.truncate 15)
                            ((Unified.evalComb m.cpu inp).dataOut.truncate 16)
                     else m.hackRam } := by
    dsimp only [Unified.stepMachine, inp, instr32, a15]
    simp only [hMode]
  have hHStep :
      Hack.stepMachine rom { cpu := projHackState m.cpu, ram := m.hackRam } =
        { cpu := Hack.step (projHackState m.cpu) (toHackInput inp)
          ram := if (Hack.evalComb (projHackState m.cpu) (toHackInput inp)).writeM
                 then Hack.updateRam m.hackRam
                        (Hack.evalComb (projHackState m.cpu) (toHackInput inp)).addressM
                        (Hack.evalComb (projHackState m.cpu) (toHackInput inp)).outM
                 else m.hackRam } := by
    dsimp only [Hack.stepMachine]
    rw [hToHackInp]
  rw [hUStep, hHStep]
  refine ⟨hStepCpu, ?_, rfl, hAlign', hLat'⟩
  dsimp only []
  rw [hWm, hAddr]
  by_cases hw : (Hack.evalComb (projHackState m.cpu) (toHackInput inp)).writeM = true
  · simp [hw, hOutOnW hw]
  · simp [hw]

/-- Multi-cycle machine-level bisimulation in latched `.hack` mode. -/
theorem unified_runMachine_hack_latched (rom : Hack.Rom) (n : Nat) (m : Unified.Machine)
    (hLatched : m.cpu.modeDet = { latched := some .hack })
    (hAlign   : HackPcAligned m.cpu)
    (hValid   : ∀ pc : BitVec 16,
                  (Hack.fetchRom rom pc).msb = false ∨
                  Hack.isStandardComp ((Hack.fetchRom rom pc).extractLsb' 6 6) = true) :
    let uFinal := Unified.runMachine (embedHackRom rom) n m
    let hFinal := Hack.runMachine rom n { cpu := projHackState m.cpu, ram := m.hackRam }
    projHackState uFinal.cpu = hFinal.cpu ∧
    uFinal.hackRam = hFinal.ram ∧
    uFinal.rvMem = m.rvMem ∧
    HackPcAligned uFinal.cpu ∧
    uFinal.cpu.modeDet = { latched := some .hack } := by
  induction n generalizing m with
  | zero => simp [Unified.runMachine, Hack.runMachine, hLatched, hAlign]
  | succ k ih =>
    have hMode : evalMode m.cpu.modeDet (embedHackRom rom m.cpu.rv.pc) = .hack := by
      simp [evalMode, hLatched]
    have hstep := unified_stepMachine_hack rom m false false false hMode hAlign hValid
    rcases hstep with ⟨hCpu, hRam, hMem, hAlign', hLat'⟩
    have ih' := ih (Unified.stepMachine (embedHackRom rom) m) hLat' hAlign'
    have hStEq :
        ({ cpu := projHackState (Unified.stepMachine (embedHackRom rom) m).cpu
           ram := (Unified.stepMachine (embedHackRom rom) m).hackRam } : Hack.Machine) =
        Hack.stepMachine rom { cpu := projHackState m.cpu, ram := m.hackRam } := by
      cases h : Hack.stepMachine rom { cpu := projHackState m.cpu, ram := m.hackRam }
      simp_all
    dsimp only [] at ih'
    rw [hStEq] at ih'
    simp only [Unified.runMachine, Hack.runMachine]
    exact ⟨ih'.1, ih'.2.1, ih'.2.2.1.trans hMem, ih'.2.2.2.1, ih'.2.2.2.2⟩

/-- **End-to-End Whole-Program Hack Machine Bisimulation Theorem**:
    For any Hack ROM `rom : Hack.Rom` whose instructions are valid Hack ISA instructions
    (e.g., any binary assembled by `has` from `m2h` or hand-written Hack assembly) and whose
    entry word at `PC = 0` satisfies `isHackEntryWord (Hack.fetchRom rom 0#16) = true`
    (such as `m2h`'s `crt0` `@16384`), any initial 32K×16-bit `ram0 : Hack.Ram`, any `mem0 : Rv32i.Mem`,
    and any cycle count `n : Nat`:
    Executing `Unified.runMachine (embedHackRom rom) n` from reset yields the **exact same**
    projected `HackState` (`A`, `D`, `PC`) and the **exact same** 16-bit Data `RAM` at all $2^{15}$
    addresses as standalone `Hack.runMachine rom n { cpu := {}, ram := ram0 }`, while leaving
    `rvMem` completely untouched. -/
theorem unified_runs_hack_rom_identically (rom : Hack.Rom)
    (ram0 : Hack.Ram) (mem0 : Rv32i.Mem) (n : Nat)
    (hEntry : isHackEntryWord (Hack.fetchRom rom 0#16) = true)
    (hValid : ∀ pc : BitVec 16,
                (Hack.fetchRom rom pc).msb = false ∨
                Hack.isStandardComp ((Hack.fetchRom rom pc).extractLsb' 6 6) = true) :
    let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
    let uFinal := Unified.runMachine (embedHackRom rom) n m0
    let hFinal := Hack.runMachine rom n { cpu := {}, ram := ram0 }
    projHackState uFinal.cpu = hFinal.cpu ∧
    uFinal.hackRam = hFinal.ram ∧
    uFinal.rvMem = mem0 := by
  let m0 : Unified.Machine := { cpu := {}, rvMem := mem0, hackRam := ram0 }
  have hProj0 : projHackState ({} : UnifiedState) = ({} : HackState) := by decide
  cases n with
  | zero =>
    simp [Unified.runMachine, Hack.runMachine, hProj0]
  | succ k =>
    have hNotRv : isRiscvFirstInstr ((Hack.fetchRom rom 0#16).zeroExtend 32) = false := by
      simpa [isHackEntryWord] using hEntry
    have hMode0 : evalMode m0.cpu.modeDet (embedHackRom rom m0.cpu.rv.pc) = .hack := by
      simp [m0, evalMode, detectFirstInstr, embedHackRom, hNotRv]
    have hAlign0 : HackPcAligned ({} : UnifiedState) := by
      dsimp [HackPcAligned]
    have hstep0 := unified_stepMachine_hack rom m0 false false false hMode0 hAlign0 hValid
    rcases hstep0 with ⟨hCpu0, hRam0, hMem0, hAlign1, hLat1⟩
    change projHackState (Unified.stepMachine (embedHackRom rom) m0).cpu =
             (Hack.stepMachine rom { cpu := projHackState ({} : UnifiedState), ram := ram0 }).cpu at hCpu0
    change (Unified.stepMachine (embedHackRom rom) m0).hackRam =
             (Hack.stepMachine rom { cpu := projHackState ({} : UnifiedState), ram := ram0 }).ram at hRam0
    rw [hProj0] at hCpu0 hRam0
    have hrun := unified_runMachine_hack_latched rom k
                   (Unified.stepMachine (embedHackRom rom) m0) hLat1 hAlign1 hValid
    have hStEq :
        ({ cpu := projHackState (Unified.stepMachine (embedHackRom rom) m0).cpu
           ram := (Unified.stepMachine (embedHackRom rom) m0).hackRam } : Hack.Machine) =
        Hack.stepMachine rom { cpu := {}, ram := ram0 } := by
      cases h : Hack.stepMachine rom { cpu := {}, ram := ram0 }
      rw [hCpu0, hRam0, h]
    dsimp only [] at hrun
    rw [hStEq] at hrun
    simp only [Unified.runMachine, Hack.runMachine]
    exact ⟨hrun.1, hrun.2.1, hrun.2.2.1.trans hMem0⟩

end HackCpuFormal.Unified
