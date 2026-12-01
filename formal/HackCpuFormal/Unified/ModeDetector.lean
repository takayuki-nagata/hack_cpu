import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Decode
import HackCpuFormal.Rv32i.Decode

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-! ### Algebraic Execution Mode & Reachable-Only Mode Detector State -/

/-- Architectural execution mode of the Unified dual-ISA processor. -/
inductive ExecMode where
  | hack   -- 16-bit Nand2Tetris Hack mode (`active_mode = '0'`)
  | rv32i  -- 32-bit RISC-V RV32I + Zicsr mode (`active_mode = '1'`)
  deriving Repr, BEq, DecidableEq

/-- Convert `ExecMode` to the hardware `active_mode` bit (`false = Hack`, `true = RV32I`). -/
def ExecMode.toBool : ExecMode → Bool
  | .hack  => false
  | .rv32i => true

/-- Architectural state of `rtl/unified/auto_mode_detector.vhd`.
    Using `Option ExecMode` structurally eliminates the unreachable state
    `(mode_latched = '0', riscv_flag = '1')`. -/
structure ModeDetState where
  latched : Option ExecMode := none
  deriving Repr, BEq, DecidableEq

/-- Detect whether the first fetched instruction at reset (`PC = 0`) is a 32-bit RISC-V instruction.
    Covers all 10 executable RV32I + Zicsr base opcodes (`R_TYPE`, `I_TYPE`, `LOAD`, `STORE`,
    `BRANCH`, `JAL`, `JALR`, `LUI`, `AUIPC`, `SYSTEM`).
    Note: `OPCODE_FENCE` (`0x0F`) is intentionally excluded from first-instruction detection so
    that Hack programs starting with `@15` (`0x000F`) are detected as Hack mode. -/
def isRiscvFirstInstr (instr : BitVec 32) : Bool :=
  let low2 := instr.extractLsb' 0 2
  let op   := instr.extractLsb' 0 7
  low2 == 0b11#2 &&
  (op == OPCODE_R_TYPE || op == OPCODE_I_TYPE ||
   op == OPCODE_LOAD   || op == OPCODE_STORE  ||
   op == OPCODE_BRANCH || op == OPCODE_JAL    ||
   op == OPCODE_JALR   || op == OPCODE_LUI    ||
   op == OPCODE_AUIPC  || op == OPCODE_SYSTEM)

/-- Classify the first fetched 32-bit instruction word into an `ExecMode`. -/
def detectFirstInstr (instr : BitVec 32) : ExecMode :=
  if isRiscvFirstInstr instr then .rv32i else .hack

/-- Predicate characterizing 16-bit Hack entry instructions (`PC = 0`) that unambiguously
    boot the Unified processor into `.hack` mode. -/
def isHackEntryWord (w16 : BitVec 16) : Bool :=
  !isRiscvFirstInstr (w16.zeroExtend 32)

/-- Combinational mode output (`evalMode`) before or after latching. -/
def evalMode (s : ModeDetState) (firstInstr : BitVec 32) : ExecMode :=
  match s.latched with
  | some m => m
  | none   => detectFirstInstr firstInstr

/-- Hardware bit output (`is_riscv_mode`) matching `rtl/unified/auto_mode_detector.vhd`. -/
def evalModeDet (s : ModeDetState) (firstInstr : BitVec 32) : Bool :=
  (evalMode s firstInstr).toBool

/-- Synchronous next-state transition of `rtl/unified/auto_mode_detector.vhd`. -/
def stepModeDet (s : ModeDetState) (reset : Bool) (firstInstr : BitVec 32) : ModeDetState :=
  if reset then
    { latched := none }
  else
    { latched := some (evalMode s firstInstr) }

/-! ### Auto Mode Detector Latch Persistence & Non-Interference Theorems -/

/-- Reset always unlatches the mode detector to `{ latched := none }`. -/
theorem modeDet_reset_unlatches (s : ModeDetState) (instr : BitVec 32) :
    stepModeDet s true instr = { latched := none } := rfl

/-- On the first non-reset cycle (`latched = none`), the combinational mode used to execute
    cycle 0 (`evalMode`) is identical to the mode latched for subsequent cycles. -/
theorem modeDet_first_cycle_consistency (instr : BitVec 32) :
    (stepModeDet { latched := none } false instr).latched =
      some (evalMode { latched := none } instr) := rfl

/-- After one non-reset cycle from any state, the execution mode is latched (`isSome = true`). -/
theorem modeDet_latches_after_one_cycle (s : ModeDetState) (instr : BitVec 32) :
    (stepModeDet s false instr).latched.isSome = true := rfl

/-- Once latched to `some m`, subsequent instructions cannot alter the detected mode while `reset = false`. -/
theorem modeDet_invariant_once_latched (m : ExecMode) (instr : BitVec 32) :
    evalMode { latched := some m } instr = m ∧
    evalModeDet { latched := some m } instr = m.toBool ∧
    stepModeDet { latched := some m } false instr = { latched := some m } :=
  ⟨rfl, rfl, rfl⟩

/-- Multi-cycle persistence: once latched to `some m`, any arbitrary sequence of non-reset
    instructions leaves the mode detector permanently in `{ latched := some m }`. -/
theorem modeDet_multi_step_persistence (m : ExecMode) (instrs : List (BitVec 32)) :
    instrs.foldl (fun st i => stepModeDet st false i) { latched := some m } =
      { latched := some m } := by
  induction instrs with
  | nil => rfl
  | cons i rest ih =>
    simp only [List.foldl_cons, stepModeDet, evalMode]
    exact ih

/-! ### First-Instruction Boot Contract & Entry-Word Disjointness Theorems -/

/-- `isRiscvFirstInstr` depends exclusively on the low 7 bits `instr[6:0]`.
    Packing a second 16-bit Hack instruction into bits `[31:16]` of a 32-bit ROM word
    never alters mode detection. -/
theorem isRiscvFirstInstr_depends_only_on_low7 (w1 w2 : BitVec 32)
    (h : w1.truncate 7 = w2.truncate 7) :
    isRiscvFirstInstr w1 = isRiscvFirstInstr w2 := by
  simp only [isRiscvFirstInstr, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE,
             OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC, OPCODE_SYSTEM]
  bv_decide

/-- Every canonical RV32I + Zicsr + Machine-Mode instruction (except `FENCE`) is detected as
    `.rv32i` mode when placed at the entry point `PC = 0`. -/
theorem rv32i_instr_boots_rv32i (i : Rv32i.Instr)
    (hnf : ∀ fm p s, i ≠ .fence fm p s) :
    detectFirstInstr i.encode = .rv32i ∧ isRiscvFirstInstr i.encode = true := by
  cases i with
  | fence fm p s => exact False.elim (hnf fm p s rfl)
  | regAlu op rd rs1 rs2 =>
    have h : isRiscvFirstInstr (encR op.toFunct7 rs2 rs1 op.toFunct3 rd) = true := by
      simp only [isRiscvFirstInstr, encR, OPCODE_R_TYPE]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | immAlu op rd rs1 =>
    have h : isRiscvFirstInstr (encI op.toImm12 rs1 op.toFunct3 rd OPCODE_I_TYPE) = true := by
      simp only [isRiscvFirstInstr, encI, OPCODE_R_TYPE, OPCODE_I_TYPE]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | lui rd imm20 =>
    have h : isRiscvFirstInstr (encU imm20 rd OPCODE_LUI) = true := by
      simp only [isRiscvFirstInstr, encU, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | auipc rd imm20 =>
    have h : isRiscvFirstInstr (encU imm20 rd OPCODE_AUIPC) = true := by
      simp only [isRiscvFirstInstr, encU, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | jal rd imm20 =>
    have h : isRiscvFirstInstr (encJ (imm20 ++ 0#1) rd) = true := by
      simp only [isRiscvFirstInstr, encJ, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | jalr rd rs1 imm12 =>
    have h : isRiscvFirstInstr (encI imm12 rs1 0b000#3 rd OPCODE_JALR) = true := by
      simp only [isRiscvFirstInstr, encI, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | branch cond rs1 rs2 imm12 =>
    have h : isRiscvFirstInstr (encB (imm12 ++ 0#1) rs2 rs1 cond.toFunct3) = true := by
      simp only [isRiscvFirstInstr, encB, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | load width rd rs1 imm12 =>
    have h : isRiscvFirstInstr (encI imm12 rs1 width.toFunct3 rd OPCODE_LOAD) = true := by
      simp only [isRiscvFirstInstr, encI, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | store width rs1 rs2 imm12 =>
    have h : isRiscvFirstInstr (encS imm12 rs2 rs1 width.toFunct3) = true := by
      simp only [isRiscvFirstInstr, encS, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | csrReg op rd rs1 csr =>
    have h : isRiscvFirstInstr (encCsr csr rs1 (op.toFunct3 false) rd) = true := by
      simp only [isRiscvFirstInstr, encCsr, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI,
                 OPCODE_AUIPC, OPCODE_SYSTEM]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | csrImm op rd uimm csr =>
    have h : isRiscvFirstInstr (encCsr csr uimm (op.toFunct3 true) rd) = true := by
      simp only [isRiscvFirstInstr, encCsr, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI,
                 OPCODE_AUIPC, OPCODE_SYSTEM]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]
  | system op =>
    have h : isRiscvFirstInstr (encCsr op.toCsrField 0#5 FUNCT3_PRIV 0#5) = true := by
      simp only [isRiscvFirstInstr, encCsr, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
                 OPCODE_STORE, OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI,
                 OPCODE_AUIPC, OPCODE_SYSTEM]; bv_decide
    simp [Rv32i.Instr.encode, detectFirstInstr, h]

/-- Every Hack instruction whose low 2 bits are not `0b11` (e.g., any even A-instruction `@(2*k)`,
    any A-instruction `@(4*k+1)` or `@(4*k+2)`, or any C-instruction with jump ≠ `JGE` and ≠ `JMP`)
    is guaranteed to boot into `.hack` mode (`isHackEntryWord = true`). -/
theorem hack_low2_ne_3_boots_hack (w16 : BitVec 16)
    (h : w16.extractLsb' 0 2 ≠ 0b11#2) :
    isHackEntryWord w16 = true ∧ detectFirstInstr (w16.zeroExtend 32) = .hack := by
  have hr : isRiscvFirstInstr (w16.zeroExtend 32) = false := by
    simp only [isRiscvFirstInstr]
    bv_decide
  simp [isHackEntryWord, detectFirstInstr, hr]

/-- The `m2h` C/MSP430 compiler startup sequence (`crt0`) begins at `PC = 0` with `@16384`
    (`0x4000`), which is guaranteed to boot the Unified processor into `.hack` mode. -/
theorem hack_crt0_16384_boots_hack :
    isHackEntryWord (Hack.mkAInstr 16384#15) = true ∧
    detectFirstInstr ((Hack.mkAInstr 16384#15).zeroExtend 32) = .hack := by
  decide

/-- `@15` (`0x000F`, used as the entry instruction in `unified_cpu_tb.vhd`) and `0;JMP` (`0xEA87`)
    both satisfy `isHackEntryWord = true` and boot into `.hack` mode. -/
theorem hack_common_entries_boot_hack :
    isHackEntryWord (Hack.mkAInstr 15#15) = true ∧
    isHackEntryWord (Hack.mkAInstr 0#15) = true ∧
    isHackEntryWord (Hack.mkAInstr 256#15) = true ∧
    isHackEntryWord (Hack.mkCInstr false 0b101010#6 0b000#3 0b111#3) = true := by
  decide

end HackCpuFormal.Unified
