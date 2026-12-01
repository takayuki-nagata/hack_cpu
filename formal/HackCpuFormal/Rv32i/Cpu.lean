import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Alu
import HackCpuFormal.Rv32i.Decode
import HackCpuFormal.Rv32i.Csrs

namespace HackCpuFormal.Rv32i

/-! ### Total, Type-Safe 32×32-Bit Architectural Register File (`x0` Structurally Hardwired to 0) -/

/-- Architectural register file of RV32I (`rtl/rv32i/rv32i_regfile.vhd`).
    `x0` is hardwired to `0#32` by representation; `x1..x31` hold 32-bit values. -/
structure RegFile where
  x1  : BitVec 32 := 0#32
  x2  : BitVec 32 := 0#32
  x3  : BitVec 32 := 0#32
  x4  : BitVec 32 := 0#32
  x5  : BitVec 32 := 0#32
  x6  : BitVec 32 := 0#32
  x7  : BitVec 32 := 0#32
  x8  : BitVec 32 := 0#32
  x9  : BitVec 32 := 0#32
  x10 : BitVec 32 := 0#32
  x11 : BitVec 32 := 0#32
  x12 : BitVec 32 := 0#32
  x13 : BitVec 32 := 0#32
  x14 : BitVec 32 := 0#32
  x15 : BitVec 32 := 0#32
  x16 : BitVec 32 := 0#32
  x17 : BitVec 32 := 0#32
  x18 : BitVec 32 := 0#32
  x19 : BitVec 32 := 0#32
  x20 : BitVec 32 := 0#32
  x21 : BitVec 32 := 0#32
  x22 : BitVec 32 := 0#32
  x23 : BitVec 32 := 0#32
  x24 : BitVec 32 := 0#32
  x25 : BitVec 32 := 0#32
  x26 : BitVec 32 := 0#32
  x27 : BitVec 32 := 0#32
  x28 : BitVec 32 := 0#32
  x29 : BitVec 32 := 0#32
  x30 : BitVec 32 := 0#32
  x31 : BitVec 32 := 0#32
  deriving Repr, BEq, DecidableEq, Inhabited

/-- Read register `addr` (`0#5` always yields `0#32`). -/
def RegFile.read (rf : RegFile) (addr : BitVec 5) : BitVec 32 :=
  if addr == 0#5  then 0#32
  else if addr == 1#5  then rf.x1
  else if addr == 2#5  then rf.x2
  else if addr == 3#5  then rf.x3
  else if addr == 4#5  then rf.x4
  else if addr == 5#5  then rf.x5
  else if addr == 6#5  then rf.x6
  else if addr == 7#5  then rf.x7
  else if addr == 8#5  then rf.x8
  else if addr == 9#5  then rf.x9
  else if addr == 10#5 then rf.x10
  else if addr == 11#5 then rf.x11
  else if addr == 12#5 then rf.x12
  else if addr == 13#5 then rf.x13
  else if addr == 14#5 then rf.x14
  else if addr == 15#5 then rf.x15
  else if addr == 16#5 then rf.x16
  else if addr == 17#5 then rf.x17
  else if addr == 18#5 then rf.x18
  else if addr == 19#5 then rf.x19
  else if addr == 20#5 then rf.x20
  else if addr == 21#5 then rf.x21
  else if addr == 22#5 then rf.x22
  else if addr == 23#5 then rf.x23
  else if addr == 24#5 then rf.x24
  else if addr == 25#5 then rf.x25
  else if addr == 26#5 then rf.x26
  else if addr == 27#5 then rf.x27
  else if addr == 28#5 then rf.x28
  else if addr == 29#5 then rf.x29
  else if addr == 30#5 then rf.x30
  else if addr == 31#5 then rf.x31
  else 0#32

/-- Write `val` into register `addr` (writes to `0#5` are ignored). -/
def RegFile.write (rf : RegFile) (addr : BitVec 5) (val : BitVec 32) : RegFile :=
  if addr == 0#5  then rf
  else if addr == 1#5  then { rf with x1  := val }
  else if addr == 2#5  then { rf with x2  := val }
  else if addr == 3#5  then { rf with x3  := val }
  else if addr == 4#5  then { rf with x4  := val }
  else if addr == 5#5  then { rf with x5  := val }
  else if addr == 6#5  then { rf with x6  := val }
  else if addr == 7#5  then { rf with x7  := val }
  else if addr == 8#5  then { rf with x8  := val }
  else if addr == 9#5  then { rf with x9  := val }
  else if addr == 10#5 then { rf with x10 := val }
  else if addr == 11#5 then { rf with x11 := val }
  else if addr == 12#5 then { rf with x12 := val }
  else if addr == 13#5 then { rf with x13 := val }
  else if addr == 14#5 then { rf with x14 := val }
  else if addr == 15#5 then { rf with x15 := val }
  else if addr == 16#5 then { rf with x16 := val }
  else if addr == 17#5 then { rf with x17 := val }
  else if addr == 18#5 then { rf with x18 := val }
  else if addr == 19#5 then { rf with x19 := val }
  else if addr == 20#5 then { rf with x20 := val }
  else if addr == 21#5 then { rf with x21 := val }
  else if addr == 22#5 then { rf with x22 := val }
  else if addr == 23#5 then { rf with x23 := val }
  else if addr == 24#5 then { rf with x24 := val }
  else if addr == 25#5 then { rf with x25 := val }
  else if addr == 26#5 then { rf with x26 := val }
  else if addr == 27#5 then { rf with x27 := val }
  else if addr == 28#5 then { rf with x28 := val }
  else if addr == 29#5 then { rf with x29 := val }
  else if addr == 30#5 then { rf with x30 := val }
  else { rf with x31 := val }

abbrev readReg := RegFile.read
abbrev writeReg := RegFile.write

/-- Exhaustive case-split principle for 5-bit register indices (`0#5 .. 31#5`). -/
theorem bv5_cases {P : BitVec 5 → Prop}
    (h0  : P 0#5)  (h1  : P 1#5)  (h2  : P 2#5)  (h3  : P 3#5)
    (h4  : P 4#5)  (h5  : P 5#5)  (h6  : P 6#5)  (h7  : P 7#5)
    (h8  : P 8#5)  (h9  : P 9#5)  (h10 : P 10#5) (h11 : P 11#5)
    (h12 : P 12#5) (h13 : P 13#5) (h14 : P 14#5) (h15 : P 15#5)
    (h16 : P 16#5) (h17 : P 17#5) (h18 : P 18#5) (h19 : P 19#5)
    (h20 : P 20#5) (h21 : P 21#5) (h22 : P 22#5) (h23 : P 23#5)
    (h24 : P 24#5) (h25 : P 25#5) (h26 : P 26#5) (h27 : P 27#5)
    (h28 : P 28#5) (h29 : P 29#5) (h30 : P 30#5) (h31 : P 31#5)
    (r : BitVec 5) : P r := by
  have hor :
      r = 0#5  ∨ r = 1#5  ∨ r = 2#5  ∨ r = 3#5  ∨ r = 4#5  ∨ r = 5#5  ∨ r = 6#5  ∨ r = 7#5  ∨
      r = 8#5  ∨ r = 9#5  ∨ r = 10#5 ∨ r = 11#5 ∨ r = 12#5 ∨ r = 13#5 ∨ r = 14#5 ∨ r = 15#5 ∨
      r = 16#5 ∨ r = 17#5 ∨ r = 18#5 ∨ r = 19#5 ∨ r = 20#5 ∨ r = 21#5 ∨ r = 22#5 ∨ r = 23#5 ∨
      r = 24#5 ∨ r = 25#5 ∨ r = 26#5 ∨ r = 27#5 ∨ r = 28#5 ∨ r = 29#5 ∨ r = 30#5 ∨ r = 31#5 := by
    bv_decide
  rcases hor with
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact h0
  · exact h1
  · exact h2
  · exact h3
  · exact h4
  · exact h5
  · exact h6
  · exact h7
  · exact h8
  · exact h9
  · exact h10
  · exact h11
  · exact h12
  · exact h13
  · exact h14
  · exact h15
  · exact h16
  · exact h17
  · exact h18
  · exact h19
  · exact h20
  · exact h21
  · exact h22
  · exact h23
  · exact h24
  · exact h25
  · exact h26
  · exact h27
  · exact h28
  · exact h29
  · exact h30
  · exact h31

@[simp]
theorem RegFile.read_zero (rf : RegFile) :
    rf.read 0#5 = 0#32 := rfl

@[simp]
theorem RegFile.write_zero (rf : RegFile) (val : BitVec 32) :
    rf.write 0#5 val = rf := rfl

@[simp]
theorem RegFile.read_empty (r : BitVec 5) :
    ({} : RegFile).read r = 0#32 := by
  induction r using bv5_cases <;> rfl

@[simp]
theorem RegFile.read_write_self (rf : RegFile) (r : BitVec 5) (val : BitVec 32) (h : r ≠ 0#5) :
    (rf.write r val).read r = val := by
  revert h
  induction r using bv5_cases <;> intro h <;> first | exact False.elim (h rfl) | rfl

@[simp]
theorem RegFile.read_write_ne (rf : RegFile) (rd rs : BitVec 5) (val : BitVec 32) (h : rs ≠ rd) :
    (rf.write rd val).read rs = rf.read rs := by
  have hne : (rs == rd) = false := beq_eq_false_iff_ne.mpr h
  revert hne
  induction rd using bv5_cases <;>
  · intro hne
    dsimp only [RegFile.write, RegFile.read]
    rw [hne]
    rfl

theorem RegFile.ext {rf1 rf2 : RegFile} (h : ∀ r : BitVec 5, rf1.read r = rf2.read r) :
    rf1 = rf2 := by
  cases rf1; cases rf2
  congr
  · exact h 1#5
  · exact h 2#5
  · exact h 3#5
  · exact h 4#5
  · exact h 5#5
  · exact h 6#5
  · exact h 7#5
  · exact h 8#5
  · exact h 9#5
  · exact h 10#5
  · exact h 11#5
  · exact h 12#5
  · exact h 13#5
  · exact h 14#5
  · exact h 15#5
  · exact h 16#5
  · exact h 17#5
  · exact h 18#5
  · exact h 19#5
  · exact h 20#5
  · exact h 21#5
  · exact h 22#5
  · exact h 23#5
  · exact h 24#5
  · exact h 25#5
  · exact h 26#5
  · exact h 27#5
  · exact h 28#5
  · exact h 29#5
  · exact h 30#5
  · exact h 31#5

/-! ### CPU State & I/O Structures (`rtl/rv32i/rv32i_cpu.vhd`) -/

structure Rv32iState where
  pc   : BitVec 32 := 0#32
  regs : RegFile   := {}
  csrs : CsrState  := {}
  deriving Repr, BEq, DecidableEq

abbrev State := Rv32iState

structure Rv32iInput where
  instr    : BitVec 32
  dataIn   : BitVec 32
  reset    : Bool
  timerIrq : Bool := false
  extIrq   : Bool := false
  swIrq    : Bool := false
  deriving Repr, BEq, DecidableEq

abbrev Input := Rv32iInput

structure Rv32iOutput where
  pcOut    : BitVec 32
  dataAddr : BitVec 32
  dataOut  : BitVec 32
  memWrite : Bool
  memWstrb : BitVec 4
  deriving Repr, BEq, DecidableEq

abbrev Output := Rv32iOutput

/-! ### Sub-Word Load & Store Steering and 4-Bit Byte-Strobe Memory Interface -/

/-- Sub-word load steering (`LB`, `LBU`, `LH`, `LHU`, `LW`). -/
def steerLoad (funct3 : BitVec 3) (addrLow2 : BitVec 2) (dataIn : BitVec 32) : BitVec 32 :=
  let b0 := dataIn.extractLsb' 0 8
  let b1 := dataIn.extractLsb' 8 8
  let b2 := dataIn.extractLsb' 16 8
  let b3 := dataIn.extractLsb' 24 8
  let h0 := dataIn.extractLsb' 0 16
  let h1 := dataIn.extractLsb' 16 16
  if funct3 == FUNCT3_LB then
    let sel := if addrLow2 == 0#2 then b0 else if addrLow2 == 1#2 then b1 else if addrLow2 == 2#2 then b2 else b3
    sel.signExtend 32
  else if funct3 == FUNCT3_LBU then
    let sel := if addrLow2 == 0#2 then b0 else if addrLow2 == 1#2 then b1 else if addrLow2 == 2#2 then b2 else b3
    sel.zeroExtend 32
  else if funct3 == FUNCT3_LH then
    let sel := if addrLow2.getLsbD 1 == false then h0 else h1
    sel.signExtend 32
  else if funct3 == FUNCT3_LHU then
    let sel := if addrLow2.getLsbD 1 == false then h0 else h1
    sel.zeroExtend 32
  else
    dataIn

/-- Sub-word store lane replication (`SB` replicates low byte 4×, `SH` replicates low halfword 2×, `SW` passes word). -/
def steerStore (funct3 : BitVec 3) (rs2Data : BitVec 32) : BitVec 32 :=
  let b0 := rs2Data.truncate 8
  let h0 := rs2Data.truncate 16
  if funct3 == FUNCT3_SB then
    b0 ++ b0 ++ b0 ++ b0
  else if funct3 == FUNCT3_SH then
    h0 ++ h0
  else
    rs2Data

/-- Compute 4-bit byte-enable write strobe (`mem_wstrb`) for an active store instruction. -/
def storeWstrb (funct3 : BitVec 3) (addrLow2 : BitVec 2) : BitVec 4 :=
  if funct3 == FUNCT3_SB then
    if addrLow2 == 0#2 then 0b0001#4
    else if addrLow2 == 1#2 then 0b0010#4
    else if addrLow2 == 2#2 then 0b0100#4
    else 0b1000#4
  else if funct3 == FUNCT3_SH then
    if addrLow2.getLsbD 1 == false then 0b0011#4 else 0b1100#4
  else if funct3 == FUNCT3_SW then
    0b1111#4
  else
    0b0000#4

/-- Apply a 4-bit byte-strobed write (`wdata`, `wstrb`) to an existing 32-bit memory word `oldWord`. -/
def applyByteStrobe (oldWord wdata : BitVec 32) (wstrb : BitVec 4) : BitVec 32 :=
  let b0 := if wstrb.getLsbD 0 then wdata.extractLsb' 0 8  else oldWord.extractLsb' 0 8
  let b1 := if wstrb.getLsbD 1 then wdata.extractLsb' 8 8  else oldWord.extractLsb' 8 8
  let b2 := if wstrb.getLsbD 2 then wdata.extractLsb' 16 8 else oldWord.extractLsb' 16 8
  let b3 := if wstrb.getLsbD 3 then wdata.extractLsb' 24 8 else oldWord.extractLsb' 24 8
  b3 ++ b2 ++ b1 ++ b0

/-! ### Cycle-Accurate Operational Semantics -/

/-- Shared ALU control decoder for RV32I R-type and I-type integer instructions. -/
def selectAluCtrl (funct3 : BitVec 3) (altBit : Bool) (allowSub : Bool) : BitVec 4 :=
  if funct3 == FUNCT3_ADD_SUB then (if allowSub && altBit then ALU_SUB else ALU_ADD)
  else if funct3 == FUNCT3_SLL then ALU_SLL
  else if funct3 == FUNCT3_SLT then ALU_SLT
  else if funct3 == FUNCT3_SLTU then ALU_SLTU
  else if funct3 == FUNCT3_XOR then ALU_XOR
  else if funct3 == FUNCT3_SRL_SRA then (if altBit then ALU_SRA else ALU_SRL)
  else if funct3 == FUNCT3_OR then ALU_OR
  else if funct3 == FUNCT3_AND then ALU_AND
  else ALU_ADD

/-- ALU operand and control selection per RV32I ISA specification. -/
def selectAluInputs (dec : DecodedRv32i) (rs1Data rs2Data pc : BitVec 32) :
    BitVec 32 × BitVec 32 × BitVec 4 :=
  if dec.opcode == OPCODE_R_TYPE then
    (rs1Data, rs2Data, selectAluCtrl dec.funct3 (dec.funct7.getLsbD 5) true)
  else if dec.opcode == OPCODE_I_TYPE then
    (rs1Data, dec.imm, selectAluCtrl dec.funct3 (dec.funct7.getLsbD 5) false)
  else if dec.opcode == OPCODE_LOAD || dec.opcode == OPCODE_STORE || dec.opcode == OPCODE_JALR then
    (rs1Data, dec.imm, ALU_ADD)
  else if dec.opcode == OPCODE_AUIPC then
    (pc, dec.imm, ALU_ADD)
  else if dec.opcode == OPCODE_LUI then
    (0#32, dec.imm, ALU_COPY_B)
  else if dec.opcode == OPCODE_BRANCH then
    (rs1Data, rs2Data, ALU_SUB)
  else
    (rs1Data, rs2Data, ALU_ADD)

/-- Evaluate conditional branch outcomes (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`). -/
def evalBranch (dec : DecodedRv32i) (aluZero : Bool) (rs1Data rs2Data : BitVec 32) : Bool :=
  if dec.opcode == OPCODE_BRANCH then
    if dec.funct3 == FUNCT3_BEQ then aluZero
    else if dec.funct3 == FUNCT3_BNE then !aluZero
    else if dec.funct3 == FUNCT3_BLT then BitVec.slt rs1Data rs2Data
    else if dec.funct3 == FUNCT3_BGE then !BitVec.slt rs1Data rs2Data
    else if dec.funct3 == FUNCT3_BLTU then BitVec.ult rs1Data rs2Data
    else if dec.funct3 == FUNCT3_BGEU then !BitVec.ult rs1Data rs2Data
    else false
  else false

/-- Combinational outputs of the RV32I CPU.
    Memory writes (`memWstrb`, `memWrite`) are strictly suppressed during reset or when
    preempted by an asynchronous interrupt (`isIrqPending`). -/
def evalComb (s : Rv32iState) (inp : Rv32iInput) : Rv32iOutput :=
  let dec := rv32iDecode inp.instr
  let rs1Data := s.regs.read dec.rs1
  let rs2Data := s.regs.read dec.rs2
  let (opA, opB, ctrl) := selectAluInputs dec rs1Data rs2Data s.pc
  let aluOut := rv32iAlu opA opB ctrl
  let irqPend := isIrqPending s.csrs inp.timerIrq inp.extIrq inp.swIrq
  let wstrb : BitVec 4 :=
    if !inp.reset && !irqPend && dec.opcode == OPCODE_STORE then
      storeWstrb dec.funct3 (aluOut.result.truncate 2)
    else
      0b0000#4
  { pcOut    := s.pc
    dataAddr := aluOut.result
    dataOut  := if dec.opcode == OPCODE_STORE then steerStore dec.funct3 rs2Data else rs2Data
    memWrite := wstrb != 0b0000#4
    memWstrb := wstrb }

/-- Returns `true` iff `(funct3, funct7)` is a valid RV32I base R-type encoding
    (`funct7 = 0000000`, or `funct7 = 0100000` for `SUB` / `SRA`). Rejects M-extension (`MUL`) etc. -/
def isValidRTypeFunct7 (funct3 : BitVec 3) (funct7 : BitVec 7) : Bool :=
  funct7 == 0b0000000#7 ||
  (funct7 == 0b0100000#7 && (funct3 == FUNCT3_ADD_SUB || funct3 == FUNCT3_SRL_SRA))

/-- Returns `true` iff `(funct3, funct7)` is a valid RV32I I-type ALU encoding
    (`SLLI` requires `funct7 = 0000000`; `SRLI`/`SRAI` require `0000000` or `0100000`). -/
def isValidITypeFunct7 (funct3 : BitVec 3) (funct7 : BitVec 7) : Bool :=
  if funct3 == FUNCT3_SLL then funct7 == 0b0000000#7
  else if funct3 == FUNCT3_SRL_SRA then funct7 == 0b0000000#7 || funct7 == 0b0100000#7
  else true

/-- Returns `true` iff `funct3` is a valid RV32I load width (`LB`, `LH`, `LW`, `LBU`, `LHU`). -/
def isValidLoadFunct3 (funct3 : BitVec 3) : Bool :=
  funct3 == FUNCT3_LB || funct3 == FUNCT3_LH || funct3 == FUNCT3_LW ||
  funct3 == FUNCT3_LBU || funct3 == FUNCT3_LHU

/-- Returns `true` iff `funct3` is a valid Zicsr read/write operation (excludes `000` PRIV and `100` reserved). -/
def isValidCsrFunct3 (funct3 : BitVec 3) : Bool :=
  funct3 != FUNCT3_PRIV && funct3 != 0b100#3

/-- Single-cycle synchronous state transition per RV32I + Zicsr + Machine Trap ISA specification.
    When an asynchronous interrupt is pending (`irqPend = true`), the instruction at `s.pc` is
    preempted before execution (`nextRegs = s.regs`, `mepc = s.pc &&& ~3`, `nextPc = mtvec`).
    Any encoding with `Instr.decode? inp.instr = none` executes strictly as a NOP (`pc + 4`). -/
def step (s : Rv32iState) (inp : Rv32iInput) : Rv32iState :=
  if inp.reset then
    {}
  else
    let dec := rv32iDecode inp.instr
    let rs1Data := s.regs.read dec.rs1
    let rs2Data := s.regs.read dec.rs2
    let (opA, opB, ctrl) := selectAluInputs dec rs1Data rs2Data s.pc
    let aluOut := rv32iAlu opA opB ctrl
    let branchTake := evalBranch dec aluOut.zero rs1Data rs2Data

    -- System / Privileged instruction decoding per RISC-V ISA (requires rd = x0, rs1 = x0)
    let isPriv   := dec.opcode == OPCODE_SYSTEM && dec.funct3 == FUNCT3_PRIV &&
                    dec.rd == 0#5 && dec.rs1 == 0#5
    let isEcall  := isPriv && dec.csrAddr == 0x000#12
    let isEbreak := isPriv && dec.csrAddr == 0x001#12
    let isMret   := isPriv && dec.csrAddr == 0x302#12

    let irqPend   := isIrqPending s.csrs inp.timerIrq inp.extIrq inp.swIrq
    let trapEntry := irqPend || isEcall || isEbreak
    let trapCause : BitVec 32 :=
      if irqPend then
        selectIrqCause s.csrs inp.timerIrq inp.extIrq inp.swIrq
      else if isEcall then
        TrapCause.ecallM.toWord
      else if isEbreak then
        TrapCause.breakpoint.toWord
      else
        0#32

    let isCsrOp := dec.opcode == OPCODE_SYSTEM && isValidCsrFunct3 dec.funct3
    let csrOp := if isCsrOp then dec.funct3 else 0b000#3
    let csrWdata :=
      if dec.funct3 == FUNCT3_CSRRWI || dec.funct3 == FUNCT3_CSRRSI || dec.funct3 == FUNCT3_CSRRCI
      then dec.uimm else rs1Data
    let csrRdata := readCsr s.csrs dec.csrAddr inp.timerIrq inp.extIrq inp.swIrq

    let isJalrValid := dec.opcode == OPCODE_JALR && dec.funct3 == 0b000#3
    let loadVal := steerLoad dec.funct3 (aluOut.result.truncate 2) inp.dataIn
    let (regWe, regWrData) : Bool × BitVec 32 :=
      if trapEntry then
        (false, 0#32)
      else if dec.opcode == OPCODE_R_TYPE then
        if isValidRTypeFunct7 dec.funct3 dec.funct7 then (true, aluOut.result) else (false, 0#32)
      else if dec.opcode == OPCODE_I_TYPE then
        if isValidITypeFunct7 dec.funct3 dec.funct7 then (true, aluOut.result) else (false, 0#32)
      else if dec.opcode == OPCODE_LUI || dec.opcode == OPCODE_AUIPC then
        (true, aluOut.result)
      else if dec.opcode == OPCODE_LOAD then
        if isValidLoadFunct3 dec.funct3 then (true, loadVal) else (false, 0#32)
      else if dec.opcode == OPCODE_JAL || isJalrValid then
        (true, s.pc + 4#32)
      else if isCsrOp then
        (true, csrRdata)
      else
        (false, 0#32)

    let nextRegs := if regWe then s.regs.write dec.rd regWrData else s.regs
    let nextCsrs := stepCsrs s.csrs false dec.csrAddr csrWdata csrOp
                      trapEntry trapCause s.pc 0#32 isMret
                      inp.timerIrq inp.extIrq inp.swIrq
    let nextPc : BitVec 32 :=
      if trapEntry then s.csrs.mtvec
      else if isMret then s.csrs.mepc
      else if dec.opcode == OPCODE_JAL then s.pc + dec.imm
      else if isJalrValid then (rs1Data + dec.imm) &&& 0xFFFFFFFE#32
      else if branchTake then s.pc + dec.imm
      else s.pc + 4#32

    { pc := nextPc, regs := nextRegs, csrs := nextCsrs }

/-! ### Architectural Invariants & Specification Theorems -/

/-- Register `x0` is hardwired to 0 regardless of any write operation. -/
theorem x0_always_zero (regs : RegFile) (rd : BitVec 5) (val : BitVec 32) :
    (regs.write rd val).read 0#5 = 0#32 := rfl

/-- After any CPU step, reading `x0` still yields 0. -/
theorem step_preserves_x0 (s : Rv32iState) (inp : Rv32iInput) :
    (step s inp).regs.read 0#5 = 0#32 := rfl

/-- Reset clears PC, all general-purpose registers, and all CSRs, and suppresses memory writes. -/
theorem step_reset_spec (s : Rv32iState) (inp : Rv32iInput) (h : inp.reset = true) :
    step s inp = {} ∧ (evalComb s inp).memWrite = false ∧ (evalComb s inp).memWstrb = 0#4 := by
  simp [step, evalComb, h]

/-- `memWrite` is asserted if and only if at least one byte strobe in `memWstrb` is active. -/
theorem evalComb_memWrite_iff_wstrb (s : Rv32iState) (inp : Rv32iInput) :
    (evalComb s inp).memWrite = ((evalComb s inp).memWstrb != 0#4) := rfl

/-- **Interrupt Preemption Atomicity Theorem**:
    When an asynchronous interrupt is pending (`isIrqPending = true`, `reset = false`),
    the preempted instruction at `s.pc` causes ZERO memory writes (`memWstrb = 0#4`, `memWrite = false`),
    ZERO general-purpose register writes (`(step s inp).regs = s.regs`), saves `mepc = s.pc`,
    records the masked prioritized `mcause`, and vectors `pc` to `s.csrs.mtvec`. -/
theorem irq_preempts_without_side_effects (s : Rv32iState) (inp : Rv32iInput)
    (hres : inp.reset = false)
    (hirq : isIrqPending s.csrs inp.timerIrq inp.extIrq inp.swIrq = true) :
    (evalComb s inp).memWstrb = 0#4 ∧
    (evalComb s inp).memWrite = false ∧
    (step s inp).regs = s.regs ∧
    (step s inp).pc = s.csrs.mtvec ∧
    (step s inp).csrs.mepc = (s.pc &&& 0xFFFFFFFC#32) ∧
    (step s inp).csrs.mcause = selectIrqCause s.csrs inp.timerIrq inp.extIrq inp.swIrq := by
  simp [evalComb, step, stepCsrs, hres, hirq]

/-- `JALR` target address always has LSB cleared per RISC-V Base ISA spec. -/
theorem jalr_target_lsb_zero (rs1Val imm : BitVec 32) :
    ((rs1Val + imm) &&& 0xFFFFFFFE#32).getLsbD 0 = false := by
  bv_decide

/-- `JALR` with `rd = rs1` (`jalr rd, imm(rd)`) computes target address from the *old* `regs[rd]`
    while writing the link address `pc + 4` into `regs[rd]`. -/
theorem step_jalr_same_rd_rs1 (s : Rv32iState) (rd : BitVec 5) (imm12 : BitVec 12)
    (dataIn : BitVec 32) (hrd : rd ≠ 0#5)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput :=
      { instr := (Instr.jalr rd rd imm12).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = ((s.regs.read rd + imm12.signExtend 32) &&& 0xFFFFFFFE#32) ∧
    s'.regs.read rd = s.pc + 4#32 := by
  have hdec := decode_encI imm12 rd 0b000#3 rd OPCODE_JALR (Or.inr (Or.inr rfl))
  rcases hdec with ⟨hop, hrd_dec, hf3, hrs1, himm, _, _⟩
  simp only [Instr.encode, step, hnoirq, hop, hrd_dec, hf3, hrs1, himm]
  simp [hrd, OPCODE_JALR, OPCODE_SYSTEM, OPCODE_R_TYPE, OPCODE_I_TYPE,
        OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD, OPCODE_JAL]

/-- `CSRRW` with `rd = rs1` (`csrrw rd, csr, rd`, e.g. `mscratch`) atomically swaps `regs[rd]`
    and the target CSR in a single clock cycle. -/
theorem step_csrrw_atomic_swap_mscratch (s : Rv32iState) (rd : BitVec 5)
    (dataIn : BitVec 32) (hrd : rd ≠ 0#5)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput :=
      { instr := (Instr.csrReg .rw rd rd CSR_MSCRATCH).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.regs.read rd = s.csrs.mscratch ∧
    s'.csrs.mscratch = s.regs.read rd ∧
    s'.pc = s.pc + 4#32 := by
  have hdec := decode_encCsr CSR_MSCRATCH rd FUNCT3_CSRRW rd
  rcases hdec with ⟨hop, hcsr, hrs1, hf3, hrd_dec, _⟩
  simp only [Instr.encode, CsrRmwOp.toFunct3, step, evalBranch,
             hnoirq, hop, hcsr, hrs1, hf3, hrd_dec]
  simp [stepCsrs, writeCsr, readCsr, isValidCsrFunct3, hrd,
        OPCODE_SYSTEM, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC,
        OPCODE_LOAD, OPCODE_JAL, OPCODE_JALR, OPCODE_BRANCH,
        FUNCT3_CSRRW, FUNCT3_PRIV, FUNCT3_CSRRWI, FUNCT3_CSRRSI, FUNCT3_CSRRCI,
        CSR_MSCRATCH, CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC]

/-- `FENCE` executes as an architectural no-op advancing `pc` by 4 without altering registers,
    CSRs, or memory. -/
theorem step_fence_nop (s : Rv32iState) (fm pred succ : BitVec 4) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput :=
      { instr := (Instr.fence fm pred succ).encode, dataIn := dataIn, reset := false }
    step s inp = { s with pc := s.pc + 4#32 } ∧
    (evalComb s inp).memWstrb = 0#4 ∧
    (evalComb s inp).memWrite = false := by
  have hop : (rv32iDecode (encFence fm pred succ)).opcode = OPCODE_FENCE := by
    simp only [rv32iDecode, encFence]; bv_decide
  simp only [Instr.encode, step, evalComb, evalBranch, hnoirq, hop]
  simp [stepCsrs, OPCODE_FENCE, OPCODE_STORE, OPCODE_SYSTEM, OPCODE_R_TYPE, OPCODE_I_TYPE,
        OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD, OPCODE_JAL, OPCODE_JALR, OPCODE_BRANCH]

/-! ### Complete 6-Way Conditional Branch Theorems -/

theorem evalBranch_spec (dec : DecodedRv32i) (rs1Data rs2Data : BitVec 32)
    (hop : dec.opcode = OPCODE_BRANCH) :
    let aluZ := (rv32iAlu rs1Data rs2Data ALU_SUB).zero
    (dec.funct3 = FUNCT3_BEQ  → evalBranch dec aluZ rs1Data rs2Data = (rs1Data == rs2Data)) ∧
    (dec.funct3 = FUNCT3_BNE  → evalBranch dec aluZ rs1Data rs2Data = (rs1Data != rs2Data)) ∧
    (dec.funct3 = FUNCT3_BLT  → evalBranch dec aluZ rs1Data rs2Data = BitVec.slt rs1Data rs2Data) ∧
    (dec.funct3 = FUNCT3_BGE  → evalBranch dec aluZ rs1Data rs2Data = !BitVec.slt rs1Data rs2Data) ∧
    (dec.funct3 = FUNCT3_BLTU → evalBranch dec aluZ rs1Data rs2Data = BitVec.ult rs1Data rs2Data) ∧
    (dec.funct3 = FUNCT3_BGEU → evalBranch dec aluZ rs1Data rs2Data = !BitVec.ult rs1Data rs2Data) := by
  have hz : (rv32iAlu rs1Data rs2Data ALU_SUB).zero = (rs1Data == rs2Data) := by
    simp only [rv32iAlu, ALU_SUB, ALU_ADD]; bv_decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
  · intro hf3
    simp only [evalBranch, hop, hf3, hz,
               FUNCT3_BEQ, FUNCT3_BNE, FUNCT3_BLT, FUNCT3_BGE, FUNCT3_BLTU, FUNCT3_BGEU]
    bv_decide

/-! ### Sub-Word Store-to-Load Byte-Lane Roundtrip & Frame Invariance Theorems (`bv_decide`) -/

/-- `LBU` always zero-extends (upper 24 bits are zero) for all byte offsets. -/
theorem steerLoad_lbu_upper_zero (off : BitVec 2) (data : BitVec 32) :
    ((steerLoad FUNCT3_LBU off data) >>> 8) = 0#32 := by
  simp only [steerLoad, FUNCT3_LBU, FUNCT3_LB]; bv_decide

/-- `LHU` always zero-extends (upper 16 bits are zero) for all halfword offsets. -/
theorem steerLoad_lhu_upper_zero (off : BitVec 2) (data : BitVec 32) :
    ((steerLoad FUNCT3_LHU off data) >>> 16) = 0#32 := by
  simp only [steerLoad, FUNCT3_LHU, FUNCT3_LB, FUNCT3_LBU, FUNCT3_LH]; bv_decide

/-- **Store-to-Load Byte (`SB` → `LB`/`LBU`) Roundtrip & Frame Theorem**:
    Writing a byte via `steerStore FUNCT3_SB` and `storeWstrb FUNCT3_SB off` into `oldWord`
    and reading back at the same offset `off` with `LB` (or `LBU`) yields the sign-extended
    (or zero-extended) low 8 bits of `rs2`, while reading any other byte offset `off' ≠ off`
    returns the original byte of `oldWord` untouched. -/
theorem store_load_roundtrip_sb (oldWord rs2 : BitVec 32) (off off' : BitVec 2) :
    let newWord := applyByteStrobe oldWord (steerStore FUNCT3_SB rs2) (storeWstrb FUNCT3_SB off)
    steerLoad FUNCT3_LB  off newWord = (rs2.truncate 8).signExtend 32 ∧
    steerLoad FUNCT3_LBU off newWord = (rs2.truncate 8).zeroExtend 32 ∧
    (off' ≠ off → steerLoad FUNCT3_LBU off' newWord = steerLoad FUNCT3_LBU off' oldWord) := by
  simp only [applyByteStrobe, steerStore, storeWstrb, steerLoad,
             FUNCT3_SB, FUNCT3_LB, FUNCT3_LBU]
  bv_decide

/-- **Store-to-Load Halfword (`SH` → `LH`/`LHU`) Roundtrip & Frame Theorem**:
    Writing a halfword via `steerStore FUNCT3_SH` and `storeWstrb FUNCT3_SH off` into `oldWord`
    and reading back at `off` with `LH` (or `LHU`) yields the sign-extended (or zero-extended)
    low 16 bits of `rs2`, while the opposite halfword (`off' ^^^ 0b10#2`) is preserved untouched. -/
theorem store_load_roundtrip_sh (oldWord rs2 : BitVec 32) (off : BitVec 2) :
    let newWord := applyByteStrobe oldWord (steerStore FUNCT3_SH rs2) (storeWstrb FUNCT3_SH off)
    steerLoad FUNCT3_LH  off newWord = (rs2.truncate 16).signExtend 32 ∧
    steerLoad FUNCT3_LHU off newWord = (rs2.truncate 16).zeroExtend 32 ∧
    steerLoad FUNCT3_LHU (off ^^^ 0b10#2) newWord = steerLoad FUNCT3_LHU (off ^^^ 0b10#2) oldWord := by
  simp only [applyByteStrobe, steerStore, storeWstrb, steerLoad,
             FUNCT3_SH, FUNCT3_SB, FUNCT3_LH, FUNCT3_LHU, FUNCT3_LB, FUNCT3_LBU]
  bv_decide

/-- **Store-to-Load Word (`SW` → `LW`) Roundtrip Theorem**:
    Writing a 32-bit word via `steerStore FUNCT3_SW` and `storeWstrb FUNCT3_SW off`
    and reading back with `LW` recovers `rs2` identically. -/
theorem store_load_roundtrip_sw (oldWord rs2 : BitVec 32) (off : BitVec 2) :
    let newWord := applyByteStrobe oldWord (steerStore FUNCT3_SW rs2) (storeWstrb FUNCT3_SW off)
    steerLoad FUNCT3_LW off newWord = rs2 := by
  simp only [applyByteStrobe, steerStore, storeWstrb, steerLoad,
             FUNCT3_SW, FUNCT3_SH, FUNCT3_SB, FUNCT3_LW, FUNCT3_LH, FUNCT3_LHU, FUNCT3_LB, FUNCT3_LBU]
  bv_decide

/-! ### Closed Architectural Machine Semantics (CPU + Instruction ROM + Byte-Strobed 32-Bit RAM) -/

/-- Word-aligned 32-bit instruction ROM (`wordAddr = pc[31:2] : BitVec 30 → BitVec 32`). -/
abbrev Rom := BitVec 30 → BitVec 32

/-- Word-aligned 32-bit byte-strobed Data RAM (`wordAddr = addr[31:2] : BitVec 30 → BitVec 32`). -/
abbrev Mem := BitVec 30 → BitVec 32

/-- Closed RV32I machine state combining CPU architectural state with 32-bit Data RAM. -/
structure Machine where
  cpu : Rv32iState := {}
  mem : Mem := fun _ => 0#32

/-- Extract the 30-bit word index `addr[31:2]` from a 32-bit byte address. -/
def wordIndex (addr : BitVec 32) : BitVec 30 :=
  addr.extractLsb' 2 30

/-- Update a 32-bit word in `Mem` at `wordIndex addr` using 4-bit byte strobes `wstrb`. -/
def updateMemStrobed (mem : Mem) (addr wdata : BitVec 32) (wstrb : BitVec 4) : Mem :=
  if wstrb == 0#4 then
    mem
  else
    let idx := wordIndex addr
    let newWord := applyByteStrobe (mem idx) wdata wstrb
    fun a => if a == idx then newWord else mem a

/-- Execute a single RV32I machine cycle (with optional external interrupt inputs). -/
def stepMachine (rom : Rom) (m : Machine)
    (timerIrq extIrq swIrq : Bool := false) : Machine :=
  let instr := rom (wordIndex m.cpu.pc)
  let probeInp : Rv32iInput :=
    { instr := instr, dataIn := 0#32, reset := false,
      timerIrq := timerIrq, extIrq := extIrq, swIrq := swIrq }
  let addr := (evalComb m.cpu probeInp).dataAddr
  let inp : Rv32iInput :=
    { instr := instr, dataIn := m.mem (wordIndex addr), reset := false,
      timerIrq := timerIrq, extIrq := extIrq, swIrq := swIrq }
  let comb := evalComb m.cpu inp
  let cpu' := step m.cpu inp
  let mem' := updateMemStrobed m.mem comb.dataAddr comb.dataOut comb.memWstrb
  { cpu := cpu', mem := mem' }

/-- Per-instruction `step` specification for `LUI rd, imm20`. -/
theorem step_encode_lui (s : Rv32iState) (rd : BitVec 5) (imm20 : BitVec 20) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.lui rd imm20).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd (imm20 ++ 0#12) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encU imm20 rd OPCODE_LUI (Or.inl rfl)
  rcases hdec with ⟨hop, hrd, himm⟩
  simp only [Instr.encode, step, selectAluInputs, evalBranch, hnoirq, hop, hrd, himm]
  simp [stepCsrs, rv32iAlu, isValidCsrFunct3,
        ALU_COPY_B, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU,
        ALU_XOR, ALU_SRL, ALU_SRA, ALU_OR, ALU_AND,
        OPCODE_LUI, OPCODE_AUIPC, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `AUIPC rd, imm20`. -/
theorem step_encode_auipc (s : Rv32iState) (rd : BitVec 5) (imm20 : BitVec 20) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.auipc rd imm20).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd (s.pc + (imm20 ++ 0#12)) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encU imm20 rd OPCODE_AUIPC (Or.inr rfl)
  rcases hdec with ⟨hop, hrd, himm⟩
  simp only [Instr.encode, step, selectAluInputs, evalBranch, hnoirq, hop, hrd, himm]
  simp [stepCsrs, rv32iAlu, isValidCsrFunct3, ALU_ADD,
        OPCODE_LUI, OPCODE_AUIPC, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `ADDI rd, rs1, imm12`. -/
theorem step_encode_addi (s : Rv32iState) (rd rs1 : BitVec 5) (imm12 : BitVec 12) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.immAlu (.addi imm12) rd rs1).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd (s.regs.read rs1 + imm12.signExtend 32) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encI imm12 rs1 FUNCT3_ADD_SUB rd OPCODE_I_TYPE (Or.inl rfl)
  rcases hdec with ⟨hop, hrd, hf3, hrs1, himm, _, _⟩
  simp only [Instr.encode, ImmAluOp.toImm12, ImmAluOp.toFunct3,
             step, selectAluInputs, evalBranch, hnoirq, hop, hrd, hf3, hrs1, himm]
  simp [selectAluCtrl, stepCsrs, rv32iAlu, isValidITypeFunct7, isValidCsrFunct3, ALU_ADD, FUNCT3_ADD_SUB,
        FUNCT3_SLL, FUNCT3_SRL_SRA,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `ADD rd, rs1, rs2`. -/
theorem step_encode_add (s : Rv32iState) (rd rs1 rs2 : BitVec 5) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.regAlu .add rd rs1 rs2).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd (s.regs.read rs1 + s.regs.read rs2) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encR 0b0000000#7 rs2 rs1 FUNCT3_ADD_SUB rd
  rcases hdec with ⟨hop, hrd, hf3, hrs1, hrs2, hf7⟩
  simp only [Instr.encode, RegAluOp.toFunct7, RegAluOp.toFunct3,
             step, selectAluInputs, evalBranch, hnoirq, hop, hrd, hf3, hrs1, hrs2, hf7]
  simp [selectAluCtrl, stepCsrs, rv32iAlu, isValidRTypeFunct7, isValidCsrFunct3, ALU_ADD, FUNCT3_ADD_SUB,
        OPCODE_R_TYPE, OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `SUB rd, rs1, rs2`. -/
theorem step_encode_sub (s : Rv32iState) (rd rs1 rs2 : BitVec 5) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.regAlu .sub rd rs1 rs2).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd (s.regs.read rs1 - s.regs.read rs2) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encR 0b0100000#7 rs2 rs1 FUNCT3_ADD_SUB rd
  rcases hdec with ⟨hop, hrd, hf3, hrs1, hrs2, hf7⟩
  simp only [Instr.encode, RegAluOp.toFunct7, RegAluOp.toFunct3,
             step, selectAluInputs, evalBranch, hnoirq, hop, hrd, hf3, hrs1, hrs2, hf7]
  simp [selectAluCtrl, stepCsrs, rv32iAlu, isValidRTypeFunct7, isValidCsrFunct3, ALU_SUB, ALU_ADD, FUNCT3_ADD_SUB,
        OPCODE_R_TYPE, OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `JAL rd, imm20`. -/
theorem step_encode_jal (s : Rv32iState) (rd : BitVec 5) (imm20 : BitVec 20) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.jal rd imm20).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + (imm20 ++ 0#1).signExtend 32 ∧ s'.regs = s.regs.write rd (s.pc + 4#32) ∧ s'.csrs = s.csrs := by
  have hdec := decode_encJ (imm20 ++ 0#1) rd (by bv_decide)
  rcases hdec with ⟨hop, hrd, himm⟩
  simp only [Instr.encode, step, evalBranch, hnoirq, hop, hrd, himm]
  simp [stepCsrs, isValidCsrFunct3,
        OPCODE_LUI, OPCODE_AUIPC, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD,
        OPCODE_JALR, OPCODE_JAL, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `ECALL`. -/
theorem step_encode_ecall (s : Rv32iState) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.system .ecall).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.csrs.mtvec ∧ s'.regs = s.regs ∧
    s'.csrs.mepc = (s.pc &&& 0xFFFFFFFC#32) ∧ s'.csrs.mcause = TrapCause.ecallM.toWord := by
  have hdec := decode_encCsr 0x000#12 0#5 FUNCT3_PRIV 0#5
  rcases hdec with ⟨hop, hcsr, hrs1, hf3, hrd, _⟩
  simp only [Instr.encode, SysPrivOp.toCsrField, step, hnoirq, hop, hcsr, hrs1, hf3, hrd]
  simp [stepCsrs, OPCODE_SYSTEM, FUNCT3_PRIV]

/-- Per-instruction `step` specification for `MRET`. -/
theorem step_encode_mret (s : Rv32iState) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.system .mret).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.csrs.mepc ∧ s'.regs = s.regs ∧
    s'.csrs.mstatus.getLsbD 3 = s.csrs.mstatus.getLsbD 7 := by
  have hdec := decode_encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5
  rcases hdec with ⟨hop, hcsr, hrs1, hf3, hrd, _⟩
  simp only [Instr.encode, SysPrivOp.toCsrField, step, hnoirq, hop, hcsr, hrs1, hf3, hrd]
  have hmret := (mret_restores_mie s.csrs 0x302#12 0#32 0#3 0#32 s.pc 0#32 false false false).1
  simp only [OPCODE_SYSTEM, FUNCT3_PRIV, FUNCT3_CSRRWI, FUNCT3_CSRRSI, FUNCT3_CSRRCI,
             isValidCsrFunct3, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC,
             OPCODE_LOAD, OPCODE_JAL, OPCODE_JALR, RegFile.read_zero]
  refine ⟨rfl, rfl, ?_⟩
  simpa using hmret

/-- `step` preserves the `mepcAligned` (`mepc[1:0] = 0`) invariant on every cycle (RE-06). -/
theorem step_preserves_mepc_aligned (s : Rv32iState) (inp : Rv32iInput)
    (h : mepcAligned s.csrs) :
    mepcAligned (step s inp).csrs := by
  unfold step
  split
  · exact mepcAligned_default
  · exact stepCsrs_preserves_mepcAligned s.csrs false _ _ _ _ _ _ _ _ _ _ _ h

/-- Per-instruction `step` specification for `BEQ rs1, rs2, imm12` (RE-07). -/
theorem step_encode_beq (s : Rv32iState) (rs1 rs2 : BitVec 5) (imm12 : BitVec 12) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.branch .beq rs1 rs2 imm12).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = (if s.regs.read rs1 == s.regs.read rs2
             then s.pc + (imm12 ++ 0#1).signExtend 32
             else s.pc + 4#32) ∧
    s'.regs = s.regs ∧ s'.csrs = s.csrs := by
  have hdec := decode_encB (imm12 ++ 0#1) rs2 rs1 FUNCT3_BEQ (by bv_decide)
  rcases hdec with ⟨hop, hf3, hrs1, hrs2, himm⟩
  have hz : (s.regs.read rs1 - s.regs.read rs2 = 0#32) ↔ (s.regs.read rs1 = s.regs.read rs2) := by
    bv_decide
  simp only [Instr.encode, BranchCond.toFunct3, step, selectAluInputs, evalBranch, hnoirq,
             hop, hf3, hrs1, hrs2, himm]
  simp [stepCsrs, rv32iAlu, isValidCsrFunct3, hz,
        ALU_SUB, ALU_ADD, FUNCT3_BEQ,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD, OPCODE_STORE,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `LW rd, imm12(rs1)` (RE-07). -/
theorem step_encode_lw (s : Rv32iState) (rd rs1 : BitVec 5) (imm12 : BitVec 12) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.load .word rd rs1 imm12).encode, dataIn := dataIn, reset := false }
    let comb := evalComb s inp
    let s' := step s inp
    comb.dataAddr = s.regs.read rs1 + imm12.signExtend 32 ∧
    comb.memWrite = false ∧
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs.write rd dataIn ∧ s'.csrs = s.csrs := by
  have hdec := decode_encI imm12 rs1 FUNCT3_LW rd OPCODE_LOAD (Or.inr (Or.inl rfl))
  rcases hdec with ⟨hop, hrd, hf3, hrs1, himm, _, _⟩
  simp only [Instr.encode, LoadWidth.toFunct3, evalComb, step, selectAluInputs, evalBranch, hnoirq,
             hop, hrd, hf3, hrs1, himm]
  simp [stepCsrs, rv32iAlu, steerLoad, isValidLoadFunct3, isValidCsrFunct3,
        ALU_ADD, FUNCT3_LB, FUNCT3_LBU, FUNCT3_LH, FUNCT3_LHU, FUNCT3_LW,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD, OPCODE_STORE,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `SW rs2, imm12(rs1)` (RE-07). -/
theorem step_encode_sw (s : Rv32iState) (rs1 rs2 : BitVec 5) (imm12 : BitVec 12) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.store .word rs1 rs2 imm12).encode, dataIn := dataIn, reset := false }
    let comb := evalComb s inp
    let s' := step s inp
    comb.dataAddr = s.regs.read rs1 + imm12.signExtend 32 ∧
    comb.dataOut = s.regs.read rs2 ∧
    comb.memWrite = true ∧
    comb.memWstrb = 0b1111#4 ∧
    s'.pc = s.pc + 4#32 ∧ s'.regs = s.regs ∧ s'.csrs = s.csrs := by
  have hdec := decode_encS imm12 rs2 rs1 FUNCT3_SW
  rcases hdec with ⟨hop, hf3, hrs1, hrs2, himm⟩
  simp only [Instr.encode, StoreWidth.toFunct3, evalComb, step, selectAluInputs, evalBranch, hnoirq,
             hop, hf3, hrs1, hrs2, himm]
  simp [stepCsrs, rv32iAlu, steerStore, storeWstrb, isValidCsrFunct3,
        ALU_ADD, FUNCT3_SB, FUNCT3_SH, FUNCT3_SW,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD, OPCODE_STORE,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `SLLI rd, rs1, shamt` (RE-07). -/
theorem step_encode_slli (s : Rv32iState) (rd rs1 shamt : BitVec 5) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.immAlu (.slli shamt) rd rs1).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧
    s'.regs = s.regs.write rd (s.regs.read rs1 <<< shamt.toNat) ∧
    s'.csrs = s.csrs := by
  have hdec := decode_encI (0b0000000#7 ++ shamt) rs1 FUNCT3_SLL rd OPCODE_I_TYPE (Or.inl rfl)
  rcases hdec with ⟨hop, hrd, hf3, hrs1, himm, _, hf7⟩
  have hf70 : BitVec.extractLsb' 5 7 (0#7 ++ shamt) = 0#7 := by bv_decide
  have hsh : ∀ x : BitVec 32,
      x <<< ((BitVec.signExtend 32 (0#7 ++ shamt)).toNat % 32) = x <<< shamt.toNat := by
    intro x
    have hm : (BitVec.signExtend 32 (0#7 ++ shamt)).toNat % 32 = shamt.toNat := by
      have ht : (BitVec.signExtend 32 (0#7 ++ shamt)).truncate 5 = shamt := by bv_decide
      simpa [BitVec.truncate, BitVec.toNat_setWidth] using congrArg BitVec.toNat ht
    rw [hm]
  simp only [Instr.encode, ImmAluOp.toImm12, ImmAluOp.toFunct3,
             step, selectAluInputs, evalBranch, hnoirq, hop, hrd, hf3, hrs1, himm, hf7]
  simp [selectAluCtrl, stepCsrs, rv32iAlu, isValidITypeFunct7, isValidCsrFunct3, hf70, hsh,
        ALU_ADD, ALU_SUB, ALU_SLL, FUNCT3_ADD_SUB, FUNCT3_SLL,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `SLT rd, rs1, rs2` (RE-07). -/
theorem step_encode_slt (s : Rv32iState) (rd rs1 rs2 : BitVec 5) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.regAlu .slt rd rs1 rs2).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.pc + 4#32 ∧
    s'.regs = s.regs.write rd (if (s.regs.read rs1).slt (s.regs.read rs2) then 1#32 else 0#32) ∧
    s'.csrs = s.csrs := by
  have hdec := decode_encR 0b0000000#7 rs2 rs1 FUNCT3_SLT rd
  rcases hdec with ⟨hop, hrd, hf3, hrs1, hrs2, hf7⟩
  simp only [Instr.encode, RegAluOp.toFunct7, RegAluOp.toFunct3,
             step, selectAluInputs, evalBranch, hnoirq, hop, hrd, hf3, hrs1, hrs2, hf7]
  simp [selectAluCtrl, stepCsrs, rv32iAlu, isValidRTypeFunct7, isValidCsrFunct3,
        ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, FUNCT3_ADD_SUB, FUNCT3_SLL, FUNCT3_SLT, FUNCT3_SRL_SRA,
        OPCODE_R_TYPE, OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `CSRRS rd, csr, rs1` (RE-07). -/
theorem step_encode_csrrs (s : Rv32iState) (rd rs1 : BitVec 5) (csr : BitVec 12) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.csrReg .rs rd rs1 csr).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    let oldVal := readCsr s.csrs csr false false false
    s'.pc = s.pc + 4#32 ∧
    s'.regs = s.regs.write rd oldVal ∧
    s'.csrs = writeCsr s.csrs csr (oldVal ||| s.regs.read rs1) := by
  have hdec := decode_encCsr csr rs1 FUNCT3_CSRRS rd
  rcases hdec with ⟨hop, hcsr, hrs1, hf3, hrd, _⟩
  simp only [Instr.encode, CsrRmwOp.toFunct3, step, evalBranch, hnoirq, hop, hcsr, hrs1, hf3, hrd]
  simp [stepCsrs, isValidCsrFunct3,
        FUNCT3_PRIV, FUNCT3_CSRRW, FUNCT3_CSRRS, FUNCT3_CSRRWI, FUNCT3_CSRRSI, FUNCT3_CSRRCI,
        OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC, OPCODE_LOAD,
        OPCODE_JALR, OPCODE_JAL, OPCODE_BRANCH, OPCODE_SYSTEM]

/-- Per-instruction `step` specification for `EBREAK` (RE-07). -/
theorem step_encode_ebreak (s : Rv32iState) (dataIn : BitVec 32)
    (hnoirq : isIrqPending s.csrs false false false = false) :
    let inp : Rv32iInput := { instr := (Instr.system .ebreak).encode, dataIn := dataIn, reset := false }
    let s' := step s inp
    s'.pc = s.csrs.mtvec ∧ s'.regs = s.regs ∧
    s'.csrs.mepc = (s.pc &&& 0xFFFFFFFC#32) ∧ s'.csrs.mcause = TrapCause.breakpoint.toWord := by
  have hdec := decode_encCsr 0x001#12 0#5 FUNCT3_PRIV 0#5
  rcases hdec with ⟨hop, hcsr, hrs1, hf3, hrd, _⟩
  simp only [Instr.encode, SysPrivOp.toCsrField, step, hnoirq, hop, hcsr, hrs1, hf3, hrd]
  simp [stepCsrs, OPCODE_SYSTEM, FUNCT3_PRIV]

/-- **Reserved / Unmapped Instruction Strict NOP Theorem (RE-02)**:
    Any 32-bit word for which `Instr.decode? word = none` (unknown opcode, invalid `funct7`
    for R-type or I-type shifts, invalid `LOAD`/`STORE`/`BRANCH`/`JALR` `funct3`, reserved
    `SYSTEM funct3 = 100`, or `ECALL`/`EBREAK`/`MRET` with non-zero `rd`/`rs1`) suppresses
    memory writes, register writes, CSR writes, and traps, advancing `pc` by `+4`. -/
theorem step_invalid_instr_is_nop (s : Rv32iState) (inp : Rv32iInput)
    (hres : inp.reset = false)
    (hnoirq : isIrqPending s.csrs inp.timerIrq inp.extIrq inp.swIrq = false)
    (hinv : Instr.decode? inp.instr = none) :
    (evalComb s inp).memWrite = false ∧
    step s inp = { s with pc := s.pc + 4#32 } := by
  have hnone : (Instr.decode? inp.instr).isSome = false := by simp [hinv]
  have hfields :
      let dec := rv32iDecode inp.instr
      (dec.opcode == OPCODE_STORE → dec.funct3 != FUNCT3_SB && dec.funct3 != FUNCT3_SH && dec.funct3 != FUNCT3_SW) ∧
      (dec.opcode == OPCODE_R_TYPE → isValidRTypeFunct7 dec.funct3 dec.funct7 = false) ∧
      (dec.opcode == OPCODE_I_TYPE → isValidITypeFunct7 dec.funct3 dec.funct7 = false) ∧
      (dec.opcode == OPCODE_LUI) = false ∧
      (dec.opcode == OPCODE_AUIPC) = false ∧
      (dec.opcode == OPCODE_JAL) = false ∧
      (dec.opcode == OPCODE_JALR → (dec.funct3 == 0b000#3) = false) ∧
      (dec.opcode == OPCODE_LOAD → isValidLoadFunct3 dec.funct3 = false) ∧
      (dec.opcode == OPCODE_BRANCH →
        (dec.funct3 == FUNCT3_BEQ) = false ∧ (dec.funct3 == FUNCT3_BNE) = false ∧
        (dec.funct3 == FUNCT3_BLT) = false ∧ (dec.funct3 == FUNCT3_BGE) = false ∧
        (dec.funct3 == FUNCT3_BLTU) = false ∧ (dec.funct3 == FUNCT3_BGEU) = false) ∧
      (dec.opcode == OPCODE_SYSTEM →
        isValidCsrFunct3 dec.funct3 = false ∧
        (dec.funct3 == FUNCT3_PRIV && dec.rd == 0#5 && dec.rs1 == 0#5 && dec.csrAddr == 0x000#12) = false ∧
        (dec.funct3 == FUNCT3_PRIV && dec.rd == 0#5 && dec.rs1 == 0#5 && dec.csrAddr == 0x001#12) = false ∧
        (dec.funct3 == FUNCT3_PRIV && dec.rd == 0#5 && dec.rs1 == 0#5 && dec.csrAddr == 0x302#12) = false) := by
    clear hres hnoirq s hinv
    simp only [Instr.decode?, apply_ite Option.isSome, Option.isSome_some, Option.isSome_none] at hnone
    simp [rv32iDecode,
          isValidRTypeFunct7, isValidITypeFunct7, isValidLoadFunct3, isValidCsrFunct3,
          OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LUI, OPCODE_AUIPC, OPCODE_JAL, OPCODE_JALR,
          OPCODE_BRANCH, OPCODE_LOAD, OPCODE_STORE, OPCODE_FENCE, OPCODE_SYSTEM,
          FUNCT3_ADD_SUB, FUNCT3_SLL, FUNCT3_SLT, FUNCT3_SLTU, FUNCT3_XOR, FUNCT3_SRL_SRA,
          FUNCT3_OR, FUNCT3_AND, FUNCT3_BEQ, FUNCT3_BNE, FUNCT3_BLT, FUNCT3_BGE,
          FUNCT3_BLTU, FUNCT3_BGEU, FUNCT3_LB, FUNCT3_LH, FUNCT3_LW, FUNCT3_LBU, FUNCT3_LHU,
          FUNCT3_SB, FUNCT3_SH, FUNCT3_SW, FUNCT3_PRIV,
          FUNCT3_CSRRW, FUNCT3_CSRRS, FUNCT3_CSRRC, FUNCT3_CSRRWI, FUNCT3_CSRRSI, FUNCT3_CSRRCI] at hnone ⊢
    revert hnone
    generalize inp.instr = w
    intro hnone
    grind (splits := 20)
  rcases hfields with ⟨hst, hr, hi, hnlui, hnauipc, hnjal, hjalr, hload, hbr, hsys⟩
  constructor
  · simp only [evalComb, hres, hnoirq, Bool.not_false, Bool.true_and]
    by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_STORE
    · have hs := hst h
      simp only [Bool.and_eq_true, bne_iff_ne, ne_eq] at hs
      rcases hs with ⟨⟨hs1, hs2⟩, hs3⟩
      simp [h, storeWstrb, beq_false_of_ne hs1, beq_false_of_ne hs2, beq_false_of_ne hs3]
    · simp [h]
  · simp only [step, hres, hnoirq]
    have hjalrF : ((rv32iDecode inp.instr).opcode == OPCODE_JALR && (rv32iDecode inp.instr).funct3 == 0#3) = false := by
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_JALR
      · simp [h, hjalr h]
      · simp [h]
    have hbrF : ∀ z a b, evalBranch (rv32iDecode inp.instr) z a b = false := by
      intro z a b
      simp only [evalBranch]
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_BRANCH
      · rcases hbr h with ⟨h1, h2, h3, h4, h5, h6⟩
        simp [h, h1, h2, h3, h4, h5, h6]
      · simp [h]
    have hcsrF : ((rv32iDecode inp.instr).opcode == OPCODE_SYSTEM && isValidCsrFunct3 (rv32iDecode inp.instr).funct3) = false := by
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_SYSTEM
      · simp [h, (hsys h).1]
      · simp [h]
    have hecall : ((rv32iDecode inp.instr).opcode == OPCODE_SYSTEM &&
        (rv32iDecode inp.instr).funct3 == FUNCT3_PRIV &&
        (rv32iDecode inp.instr).rd == 0#5 &&
        (rv32iDecode inp.instr).rs1 == 0#5 &&
        (rv32iDecode inp.instr).csrAddr == 0x000#12) = false := by
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_SYSTEM
      · have h0 := (hsys h).2.1; simp only [h, Bool.true_and]; exact h0
      · simp [h]
    have hebreak : ((rv32iDecode inp.instr).opcode == OPCODE_SYSTEM &&
        (rv32iDecode inp.instr).funct3 == FUNCT3_PRIV &&
        (rv32iDecode inp.instr).rd == 0#5 &&
        (rv32iDecode inp.instr).rs1 == 0#5 &&
        (rv32iDecode inp.instr).csrAddr == 0x001#12) = false := by
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_SYSTEM
      · have h0 := (hsys h).2.2.1; simp only [h, Bool.true_and]; exact h0
      · simp [h]
    have hmret : ((rv32iDecode inp.instr).opcode == OPCODE_SYSTEM &&
        (rv32iDecode inp.instr).funct3 == FUNCT3_PRIV &&
        (rv32iDecode inp.instr).rd == 0#5 &&
        (rv32iDecode inp.instr).rs1 == 0#5 &&
        (rv32iDecode inp.instr).csrAddr == 0x302#12) = false := by
      by_cases h : (rv32iDecode inp.instr).opcode == OPCODE_SYSTEM
      · have h0 := (hsys h).2.2.2; simp only [h, Bool.true_and]; exact h0
      · simp [h]
    simp [hecall, hebreak, hmret, hcsrF, hnlui, hnauipc, hnjal, hjalrF, hbrF, stepCsrs]
    by_cases h1 : (rv32iDecode inp.instr).opcode = OPCODE_R_TYPE
    · simp [h1, hr (by simp [h1])]
    · by_cases h2 : (rv32iDecode inp.instr).opcode = OPCODE_I_TYPE
      · simp [h2, hi (by simp [h2]), OPCODE_R_TYPE, OPCODE_I_TYPE]
      · by_cases h3 : (rv32iDecode inp.instr).opcode = OPCODE_LOAD
        · simp [h3, hload (by simp [h3]), OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD]
        · simp [h1, h2, h3]

/-- Execute `n` cycles of the closed RV32I machine (without external interrupts). -/
def runMachine (rom : Rom) : Nat → Machine → Machine
  | 0, m => m
  | n + 1, m => runMachine rom n (stepMachine rom m)

/-- Execute a sequence of cycles of the closed RV32I machine with per-cycle external interrupt inputs
    `(timerIrq, extIrq, swIrq)`. -/
def runMachineWithIrqs (rom : Rom) : List (Bool × Bool × Bool) → Machine → Machine
  | [], m => m
  | (t, e, sw) :: rest, m => runMachineWithIrqs rom rest (stepMachine rom m t e sw)

theorem runMachineWithIrqs_append (rom : Rom) (xs ys : List (Bool × Bool × Bool)) (m : Machine) :
    runMachineWithIrqs rom (xs ++ ys) m = runMachineWithIrqs rom ys (runMachineWithIrqs rom xs m) := by
  induction xs generalizing m with
  | nil => rfl
  | cons hd tl ih =>
    rcases hd with ⟨t, e, sw⟩
    exact ih (stepMachine rom m t e sw)

theorem runMachine_eq_runMachineWithIrqs_none (rom : Rom) (n : Nat) (m : Machine) :
    runMachine rom n m = runMachineWithIrqs rom (List.replicate n (false, false, false)) m := by
  induction n generalizing m with
  | zero => rfl
  | succ k ih =>
    simp only [runMachine, List.replicate_succ, runMachineWithIrqs]
    exact ih (stepMachine rom m)

/-- Note: `evalComb` outputs (`pcOut`, `dataAddr`, `dataOut`, `memWrite`, `memWstrb`) do not depend
    on `inp.dataIn`, ensuring absence of combinational memory-read-to-address loops. -/
theorem evalComb_independent_of_dataIn (s : Rv32iState) (inp : Rv32iInput) (d1 d2 : BitVec 32) :
    evalComb s { inp with dataIn := d1 } = evalComb s { inp with dataIn := d2 } := rfl

theorem updateMemStrobed_zero (mem : Mem) (addr wdata : BitVec 32) :
    updateMemStrobed mem addr wdata 0#4 = mem := rfl

theorem runMachine_add (rom : Rom) (k n : Nat) (m : Machine) :
    runMachine rom (k + n) m = runMachine rom n (runMachine rom k m) := by
  induction k generalizing m with
  | zero => simp [runMachine]
  | succ k' ih =>
    rw [Nat.succ_add]
    simp only [runMachine]
    exact ih (stepMachine rom m)

end HackCpuFormal.Rv32i
