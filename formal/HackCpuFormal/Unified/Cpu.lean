import HackCpuFormal.Hack.Alu
import HackCpuFormal.Hack.Decode
import HackCpuFormal.Hack.Cpu
import HackCpuFormal.Rv32i.Alu
import HackCpuFormal.Rv32i.Decode
import HackCpuFormal.Rv32i.Csrs
import HackCpuFormal.Rv32i.Cpu
import HackCpuFormal.Unified.ModeDetector

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-! ### Hack-to-RV32I 32-Bit Micro-Op Translator Specification (`rtl/unified/hack_translator.vhd`) -/

/-- ALU operand A multiplexer selector in Hack translation mode (`op_a_sel`). -/
inductive HackOpASel where
  | regD      -- "00": D (x2)
  | operandY  -- "01": Y (A=x1 or M=data_in)
  | zero      -- "10": 0x00000000
  deriving Repr, BEq, DecidableEq

/-- ALU operand B multiplexer selector in Hack translation mode (`op_b_sel`). -/
inductive HackOpBSel where
  | operandY  -- "00": Y (A=x1 or M=data_in)
  | imm       -- "01": 32-bit immediate (0, +1, -1, or 15-bit A-instr immediate)
  | regD      -- "10": D (x2)
  deriving Repr, BEq, DecidableEq

/-- Decoded 32-bit RISC-V micro-op emitted by `hack_translator` for a 16-bit Hack instruction. -/
structure HackMicroOp where
  isCInstr : Bool
  useMem   : Bool
  opASel   : HackOpASel
  opBSel   : HackOpBSel
  aluOp    : AluOp
  imm      : BitVec 32
  weRegA   : Bool
  weRegD   : Bool
  weMem    : Bool
  jumpBits : BitVec 3
  deriving Repr, BEq, DecidableEq

/-- Pure specification of `rtl/unified/hack_translator.vhd`, translating a 16-bit Hack
    instruction into a 32-bit RV32I ALU micro-op (`x1 = A`, `x2 = D`). -/
def translateHack (instr16 : BitVec 16) : HackMicroOp :=
  if instr16.msb == false then
    -- A-Instruction: 0 vvvvvvvvvvvvvvv -> load zero-extended 15-bit immediate into x1 (A)
    { isCInstr := false
      useMem   := false
      opASel   := .regD
      opBSel   := .imm
      aluOp    := .copyB
      imm      := (instr16.truncate 15).zeroExtend 32
      weRegA   := true
      weRegD   := false
      weMem    := false
      jumpBits := 0#3 }
  else
    -- C-Instruction: 1xx a c1c2c3c4c5c6 d1d2d3 j1j2j3
    let aBit  := instr16.getLsbD 12
    let cCode := instr16.extractLsb' 6 6
    let dCode := instr16.extractLsb' 3 3
    let jCode := instr16.extractLsb' 0 3
    let (opASel, opBSel, aluOp, imm) : HackOpASel × HackOpBSel × AluOp × BitVec 32 :=
      if cCode == 0b101010#6 then      -- 0
        (.regD, .imm, .copyB, 0x00000000#32)
      else if cCode == 0b111111#6 then -- 1
        (.regD, .imm, .copyB, 0x00000001#32)
      else if cCode == 0b111010#6 then -- -1
        (.regD, .imm, .copyB, 0xFFFFFFFF#32)
      else if cCode == 0b001100#6 then -- D
        (.regD, .operandY, .copyA, 0#32)
      else if cCode == 0b110000#6 then -- A or M
        (.regD, .operandY, .copyB, 0#32)
      else if cCode == 0b001101#6 then -- !D
        (.regD, .imm, .xor, 0xFFFFFFFF#32)
      else if cCode == 0b110001#6 then -- !A or !M
        (.operandY, .imm, .xor, 0xFFFFFFFF#32)
      else if cCode == 0b001111#6 then -- -D
        (.zero, .regD, .sub, 0#32)
      else if cCode == 0b110011#6 then -- -A or -M
        (.zero, .operandY, .sub, 0#32)
      else if cCode == 0b011111#6 then -- D+1
        (.regD, .imm, .add, 0x00000001#32)
      else if cCode == 0b110111#6 then -- A+1 or M+1
        (.operandY, .imm, .add, 0x00000001#32)
      else if cCode == 0b001110#6 then -- D-1
        (.regD, .imm, .add, 0xFFFFFFFF#32)
      else if cCode == 0b110010#6 then -- A-1 or M-1
        (.operandY, .imm, .add, 0xFFFFFFFF#32)
      else if cCode == 0b000010#6 then -- D+A or D+M
        (.regD, .operandY, .add, 0#32)
      else if cCode == 0b010011#6 then -- D-A or D-M
        (.regD, .operandY, .sub, 0#32)
      else if cCode == 0b000111#6 then -- A-D or M-D
        (.operandY, .regD, .sub, 0#32)
      else if cCode == 0b000000#6 then -- D&A or D&M
        (.regD, .operandY, .and, 0#32)
      else if cCode == 0b010101#6 then -- D|A or D|M
        (.regD, .operandY, .or, 0#32)
      else                             -- Reserved cCode fallback
        (.regD, .operandY, .add, 0#32)
    { isCInstr := true
      useMem   := aBit
      opASel   := opASel
      opBSel   := opBSel
      aluOp    := aluOp
      imm      := imm
      weRegA   := dCode.getLsbD 2
      weRegD   := dCode.getLsbD 1
      weMem    := dCode.getLsbD 0
      jumpBits := jCode }

/-- Execute a translated Hack micro-op on the 32-bit RV32I ALU & register file (`x1 = A`, `x2 = D`).
    Per the canonical Unified architecture specification:
    - C-instruction 16-bit ALU results are sign-extended to 32 bits (`hackRes32`),
    - Conditional jumps evaluate on the 16-bit result (`res16 == 0`, `res16.msb`),
    - Sequential steps advance `pc` by 2 bytes (`pc + 2#32`), and jumps load the byte-scaled
      target address `((regA.truncate 16).zeroExtend 32) <<< 1` (`rv.pc = 2 * hack_pc`). -/
def evalHackMicroOp (regs : RegFile) (pc : BitVec 32)
    (instr16 : BitVec 16) (dataIn : BitVec 32) :
    BitVec 32 × BitVec 32 × Bool × BitVec 32 × BitVec 32 × BitVec 32 :=
  let uop   := translateHack instr16
  let regA  := regs.read 1#5
  let regD  := regs.read 2#5
  let hackY := if uop.useMem then dataIn else regA
  let opA   :=
    match uop.opASel with
    | .operandY => hackY
    | .zero     => 0#32
    | .regD     => regD
  let opB   :=
    match uop.opBSel with
    | .imm      => uop.imm
    | .regD     => regD
    | .operandY => hackY
  let aluRes32  := (rv32iAlu opA opB uop.aluOp.toBits).result
  let hackRes32 := if uop.isCInstr then (aluRes32.truncate 16).signExtend 32 else aluRes32
  let res16     := hackRes32.truncate 16
  let isZero    := res16 == 0#16
  let isNeg     := res16.msb
  let jumpTake  := Hack.shouldJump uop.jumpBits isZero isNeg
  let aNext     := if uop.weRegA then hackRes32 else regA
  let dNext     := if uop.weRegD then hackRes32 else regD
  let pcNext    := if jumpTake then ((regA.truncate 16).zeroExtend 32) <<< 1 else pc + 2#32
  (regA, hackRes32, uop.weMem, aNext, dNext, pcNext)

/-! ### Unified Dual-ISA Processor State, I/O, and Cycle Semantics (`rtl/unified/unified_cpu.vhd`) -/

structure UnifiedState where
  modeDet : ModeDetState := {}
  rv      : Rv32iState   := {}
  deriving Repr, BEq, DecidableEq

structure UnifiedInput where
  instr    : BitVec 32
  dataIn   : BitVec 32
  reset    : Bool
  timerIrq : Bool := false
  extIrq   : Bool := false
  swIrq    : Bool := false
  deriving Repr, BEq, DecidableEq

structure UnifiedOutput where
  pcOut      : BitVec 32
  dataAddr   : BitVec 32
  dataOut    : BitVec 32
  memWrite   : Bool
  memWstrb   : BitVec 4
  activeMode : Bool  -- false (.hack): Hack 16-bit, true (.rv32i): RISC-V 32-bit
  deriving Repr, BEq, DecidableEq

/-- Project a `UnifiedInput` into a standalone `Rv32iInput`. -/
def toRv32iInput (inp : UnifiedInput) : Rv32iInput :=
  { instr := inp.instr, dataIn := inp.dataIn, reset := inp.reset,
    timerIrq := inp.timerIrq, extIrq := inp.extIrq, swIrq := inp.swIrq }

/-- Project a `UnifiedInput` into a standalone 16-bit `HackInput`. -/
def toHackInput (inp : UnifiedInput) : HackInput :=
  { inM := inp.dataIn.truncate 16
    instruction := inp.instr.truncate 16
    reset := inp.reset }

/-- Architectural specification of `unified_cpu` combinational outputs. -/
def evalComb (s : UnifiedState) (inp : UnifiedInput) : UnifiedOutput :=
  match evalMode s.modeDet inp.instr with
  | .rv32i =>
    let rvOut := Rv32i.evalComb s.rv (toRv32iInput inp)
    { pcOut      := rvOut.pcOut
      dataAddr   := rvOut.dataAddr
      dataOut    := rvOut.dataOut
      memWrite   := rvOut.memWrite
      memWstrb   := rvOut.memWstrb
      activeMode := true }
  | .hack =>
    let (dataAddr, dataOut, rawWriteM, _, _, _) :=
      evalHackMicroOp s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn
    let wstrb : BitVec 4 := if !inp.reset && rawWriteM then 0b0011#4 else 0b0000#4
    { pcOut      := s.rv.pc
      dataAddr   := dataAddr
      dataOut    := dataOut
      memWrite   := wstrb != 0b0000#4
      memWstrb   := wstrb
      activeMode := false }

/-- Architectural specification of `unified_cpu` synchronous next-state transition. -/
def step (s : UnifiedState) (inp : UnifiedInput) : UnifiedState :=
  let nextMode := stepModeDet s.modeDet inp.reset inp.instr
  if inp.reset then
    { modeDet := nextMode, rv := {} }
  else
    match evalMode s.modeDet inp.instr with
    | .rv32i =>
      let nextRv := Rv32i.step s.rv
        { instr := inp.instr, dataIn := inp.dataIn, reset := false,
          timerIrq := inp.timerIrq, extIrq := inp.extIrq, swIrq := inp.swIrq }
      { modeDet := nextMode, rv := nextRv }
    | .hack =>
      let (_, _, _, aNext, dNext, pcNext) :=
        evalHackMicroOp s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn
      let regs1 := s.rv.regs.write 1#5 aNext
      let regs2 := regs1.write 2#5 dNext
      { modeDet := nextMode, rv := { s.rv with pc := pcNext, regs := regs2 } }

/-! ### Closed Dual-ISA Machine Semantics (`Unified.Machine`) -/

/-- Unified instruction fetch function mapping a 32-bit byte `pc` to a 32-bit instruction word. -/
abbrev UnifiedRom := BitVec 32 → BitVec 32

/-- Embed a 16-bit `Hack.Rom` at halfword byte addresses (`pc >>> 1`) for Unified execution. -/
def embedHackRom (rom : Hack.Rom) : UnifiedRom :=
  fun pc => (Hack.fetchRom rom ((pc >>> 1).truncate 16)).zeroExtend 32

/-- Embed a 32-bit word-indexed `Rv32i.Rom` at word byte addresses (`pc[31:2]`) for Unified execution. -/
def embedRv32iRom (rom : Rv32i.Rom) : UnifiedRom :=
  fun pc => rom (Rv32i.wordIndex pc)

/-- Unified Data-Bus Mapping Convention (F-13):
    A 15-bit Hack word address `a15` maps to byte address `a15 << 1` on a shared 32-bit
    little-endian byte-addressed RAM (`Rv32i.Mem`), occupying either the lower halfword
    (even `a15`) or upper halfword (odd `a15`) of word `a15[14:1]`.
    `Unified.Machine` keeps `rvMem` and `hackRam` as separate fields for downstream
    compatibility (`hack_tools`); the helpers below formalize the exact projection from a
    unified byte-addressed `Rv32i.Mem` into `Hack.Ram`. -/
def hackWordToByteAddr (a15 : BitVec 15) : BitVec 32 :=
  (a15.zeroExtend 32) <<< 1

def projectHackRamFromUnifiedMem (mem : Rv32i.Mem) : Hack.Ram :=
  fun a15 =>
    let byteAddr := hackWordToByteAddr a15
    let word := mem (Rv32i.wordIndex byteAddr)
    if byteAddr.getLsbD 1 then word.extractLsb' 16 16 else word.extractLsb' 0 16

def writeHackWordToUnifiedMem (mem : Rv32i.Mem) (a15 : BitVec 15) (val : BitVec 16) : Rv32i.Mem :=
  let byteAddr := hackWordToByteAddr a15
  let wstrb : BitVec 4 := if byteAddr.getLsbD 1 then 0b1100#4 else 0b0011#4
  let steered : BitVec 32 := if byteAddr.getLsbD 1 then val ++ 0#16 else 0#16 ++ val
  Rv32i.updateMemStrobed mem byteAddr steered wstrb

/-- Updating a 16-bit Hack word in a unified 32-bit byte-strobed RAM commutes with `projectHackRamFromUnifiedMem`. -/
theorem projectHackRam_write_eq (mem : Rv32i.Mem) (a15 : BitVec 15) (val : BitVec 16) :
    projectHackRamFromUnifiedMem (writeHackWordToUnifiedMem mem a15 val) a15 = val := by
  simp only [projectHackRamFromUnifiedMem, writeHackWordToUnifiedMem,
             Rv32i.updateMemStrobed, Rv32i.applyByteStrobe]
  cases (hackWordToByteAddr a15).getLsbD 1 <;> simp <;> bv_decide

/-- Updating a 16-bit Hack word at `a` in a unified 32-bit byte-strobed RAM preserves all other
    projected Hack RAM addresses `b ≠ a`, even when `a` and `b` share the same 32-bit word (RE-07). -/
theorem projectHackRam_write_ne (mem : Rv32i.Mem) (a b : BitVec 15) (val : BitVec 16)
    (hne : a ≠ b) :
    projectHackRamFromUnifiedMem (writeHackWordToUnifiedMem mem a val) b =
      projectHackRamFromUnifiedMem mem b := by
  simp only [projectHackRamFromUnifiedMem, writeHackWordToUnifiedMem, Rv32i.updateMemStrobed]
  by_cases hword : Rv32i.wordIndex (hackWordToByteAddr b) = Rv32i.wordIndex (hackWordToByteAddr a)
  · have hhalf : (hackWordToByteAddr a).getLsbD 1 ≠ (hackWordToByteAddr b).getLsbD 1 := by
      simp only [Rv32i.wordIndex, hackWordToByteAddr] at hword ⊢
      bv_decide
    cases ha : (hackWordToByteAddr a).getLsbD 1 <;> cases hb : (hackWordToByteAddr b).getLsbD 1
    · exact False.elim (hhalf (ha.trans hb.symm))
    · simp only [hword, Rv32i.applyByteStrobe]; simp; bv_decide
    · simp only [hword, Rv32i.applyByteStrobe]; simp; bv_decide
    · exact False.elim (hhalf (ha.trans hb.symm))
  · cases (hackWordToByteAddr a).getLsbD 1 <;> simp [hword]

/-- Closed Unified machine state combining `UnifiedState` with both a 32-bit byte-strobed
    RV32I memory map and a 16-bit Hack RAM view.
    In `.rv32i` mode, memory reads/writes access `rvMem (wordIndex addr)` via 4-bit `memWstrb`;
    in `.hack` mode, memory reads/writes access `hackRam (addr.truncate 15)` on the lower 16 bits. -/
structure Machine where
  cpu     : UnifiedState := {}
  rvMem   : Rv32i.Mem    := fun _ => 0#32
  hackRam : Hack.Ram     := fun _ => 0#16

/-- Execute a single cycle of the closed `Unified.Machine`. -/
def stepMachine (rom : UnifiedRom) (m : Machine)
    (timerIrq extIrq swIrq : Bool := false) : Machine :=
  let instr := rom m.cpu.rv.pc
  let mode  := evalMode m.cpu.modeDet instr
  let dataIn : BitVec 32 :=
    match mode with
    | .rv32i =>
      let probeInp : UnifiedInput :=
        { instr := instr, dataIn := 0#32, reset := false,
          timerIrq := timerIrq, extIrq := extIrq, swIrq := swIrq }
      let addr := (evalComb m.cpu probeInp).dataAddr
      m.rvMem (Rv32i.wordIndex addr)
    | .hack =>
      let a15 := (m.cpu.rv.regs.read 1#5).truncate 15
      (m.hackRam a15).zeroExtend 32
  let inp : UnifiedInput :=
    { instr := instr, dataIn := dataIn, reset := false,
      timerIrq := timerIrq, extIrq := extIrq, swIrq := swIrq }
  let comb := evalComb m.cpu inp
  let cpu' := step m.cpu inp
  match mode with
  | .rv32i =>
    let rvMem' := Rv32i.updateMemStrobed m.rvMem comb.dataAddr comb.dataOut comb.memWstrb
    { cpu := cpu', rvMem := rvMem', hackRam := m.hackRam }
  | .hack =>
    let hackRam' :=
      if comb.memWrite then
        Hack.updateRam m.hackRam (comb.dataAddr.truncate 15) (comb.dataOut.truncate 16)
      else
        m.hackRam
    { cpu := cpu', rvMem := m.rvMem, hackRam := hackRam' }

/-- Execute `n` cycles of the closed `Unified.Machine` (without external interrupts). -/
def runMachine (rom : UnifiedRom) : Nat → Machine → Machine
  | 0, m => m
  | n + 1, m => runMachine rom n (stepMachine rom m)

/-- Execute a sequence of cycles of `Unified.Machine` with per-cycle external interrupt inputs
    `(timerIrq, extIrq, swIrq)`. -/
def runMachineWithIrqs (rom : UnifiedRom) : List (Bool × Bool × Bool) → Machine → Machine
  | [], m => m
  | (t, e, sw) :: rest, m => runMachineWithIrqs rom rest (stepMachine rom m t e sw)

theorem runMachineWithIrqs_append (rom : UnifiedRom) (xs ys : List (Bool × Bool × Bool)) (m : Machine) :
    runMachineWithIrqs rom (xs ++ ys) m = runMachineWithIrqs rom ys (runMachineWithIrqs rom xs m) := by
  induction xs generalizing m with
  | nil => rfl
  | cons hd tl ih =>
    rcases hd with ⟨t, e, sw⟩
    exact ih (stepMachine rom m t e sw)

theorem runMachine_eq_runMachineWithIrqs_none (rom : UnifiedRom) (n : Nat) (m : Machine) :
    runMachine rom n m = runMachineWithIrqs rom (List.replicate n (false, false, false)) m := by
  induction n generalizing m with
  | zero => rfl
  | succ k ih =>
    simp only [runMachine, List.replicate_succ, runMachineWithIrqs]
    exact ih (stepMachine rom m)

theorem runMachine_add (rom : UnifiedRom) (k n : Nat) (m : Machine) :
    runMachine rom (k + n) m = runMachine rom n (runMachine rom k m) := by
  induction k generalizing m with
  | zero => simp [runMachine]
  | succ k' ih =>
    rw [Nat.succ_add]
    simp only [runMachine]
    exact ih (stepMachine rom m)

end HackCpuFormal.Unified
