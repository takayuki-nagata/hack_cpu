import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Types
import HackCpuFormal.Rv32i.Alu
import HackCpuFormal.Rv32i.Decode
import HackCpuFormal.Rv32i.Csrs

namespace HackCpuFormal.Rv32i

/-- Sub-word load steering (`LB`, `LBU`, `LH`, `LHU`, `LW`). -/
def steerLoad (funct3 : BitVec 3) (addrLow2 : BitVec 2) (dataIn : BitVec 32) : BitVec 32 :=
  let b0 := dataIn.extractLsb' 0 8
  let b1 := dataIn.extractLsb' 8 8
  let b2 := dataIn.extractLsb' 16 8
  let b3 := dataIn.extractLsb' 24 8
  let h0 := dataIn.extractLsb' 0 16
  let h1 := dataIn.extractLsb' 16 16
  if funct3 == 0b000#3 then -- LB
    let sel := if addrLow2 == 0#2 then b0 else if addrLow2 == 1#2 then b1 else if addrLow2 == 2#2 then b2 else b3
    sel.signExtend 32
  else if funct3 == 0b100#3 then -- LBU
    let sel := if addrLow2 == 0#2 then b0 else if addrLow2 == 1#2 then b1 else if addrLow2 == 2#2 then b2 else b3
    sel.zeroExtend 32
  else if funct3 == 0b001#3 then -- LH
    let sel := if addrLow2.getLsbD 1 == false then h0 else h1
    sel.signExtend 32
  else if funct3 == 0b101#3 then -- LHU
    let sel := if addrLow2.getLsbD 1 == false then h0 else h1
    sel.zeroExtend 32
  else -- LW
    dataIn

/-- ALU operand and control selection per RV32I ISA specification. -/
def selectAluInputs (dec : DecodedRv32i) (rs1Data rs2Data pc : BitVec 32) :
    BitVec 32 × BitVec 32 × BitVec 4 :=
  if dec.opcode == OPCODE_R_TYPE then
    let ctrl :=
      if dec.funct3 == FUNCT3_ADD_SUB then (if dec.funct7.getLsbD 5 then ALU_SUB else ALU_ADD)
      else if dec.funct3 == FUNCT3_SLL then ALU_SLL
      else if dec.funct3 == FUNCT3_SLT then ALU_SLT
      else if dec.funct3 == FUNCT3_SLTU then ALU_SLTU
      else if dec.funct3 == FUNCT3_XOR then ALU_XOR
      else if dec.funct3 == FUNCT3_SRL_SRA then (if dec.funct7.getLsbD 5 then ALU_SRA else ALU_SRL)
      else if dec.funct3 == FUNCT3_OR then ALU_OR
      else if dec.funct3 == FUNCT3_AND then ALU_AND
      else ALU_ADD
    (rs1Data, rs2Data, ctrl)
  else if dec.opcode == OPCODE_I_TYPE then
    let ctrl :=
      if dec.funct3 == FUNCT3_ADD_SUB then ALU_ADD
      else if dec.funct3 == FUNCT3_SLL then ALU_SLL
      else if dec.funct3 == FUNCT3_SLT then ALU_SLT
      else if dec.funct3 == FUNCT3_SLTU then ALU_SLTU
      else if dec.funct3 == FUNCT3_XOR then ALU_XOR
      else if dec.funct3 == FUNCT3_SRL_SRA then (if dec.funct7.getLsbD 5 then ALU_SRA else ALU_SRL)
      else if dec.funct3 == FUNCT3_OR then ALU_OR
      else if dec.funct3 == FUNCT3_AND then ALU_AND
      else ALU_ADD
    (rs1Data, dec.imm, ctrl)
  else if dec.opcode == OPCODE_LOAD || dec.opcode == OPCODE_STORE then
    (rs1Data, dec.imm, ALU_ADD)
  else if dec.opcode == OPCODE_AUIPC then
    (pc, dec.imm, ALU_ADD)
  else if dec.opcode == OPCODE_LUI then
    (0#32, dec.imm, ALU_COPY_B)
  else if dec.opcode == OPCODE_BRANCH then
    (rs1Data, rs2Data, ALU_SUB)
  else
    (rs1Data, rs2Data, ALU_ADD)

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

/-- Combinational outputs of the RV32I CPU. -/
def evalComb (s : Rv32iState) (inp : Rv32iInput) : Rv32iOutput :=
  let dec := rv32iDecode inp.instr
  let rs1Data := readReg s.regs dec.rs1
  let rs2Data := readReg s.regs dec.rs2
  let (opA, opB, ctrl) := selectAluInputs dec rs1Data rs2Data s.pc
  let aluOut := rv32iAlu opA opB ctrl
  { pcOut    := s.pc
    dataAddr := aluOut.result
    dataOut  := rs2Data
    memWrite := dec.opcode == OPCODE_STORE }

/-- Single-cycle synchronous state transition per RV32I + Zicsr ISA specification.
    Note: Per RISC-V Privileged Spec, ECALL/EBREAK/MRET are decoded using bits [31:20] (`csrAddr`). -/
def step (s : Rv32iState) (inp : Rv32iInput) : Rv32iState :=
  if inp.reset then
    {}
  else
    let dec := rv32iDecode inp.instr
    let rs1Data := readReg s.regs dec.rs1
    let rs2Data := readReg s.regs dec.rs2
    let (opA, opB, ctrl) := selectAluInputs dec rs1Data rs2Data s.pc
    let aluOut := rv32iAlu opA opB ctrl
    let branchTake := evalBranch dec aluOut.zero rs1Data rs2Data

    -- System / Privileged instruction decoding per RISC-V ISA (bits [31:20] = csrAddr)
    let isPriv   := dec.opcode == OPCODE_SYSTEM && dec.funct3 == FUNCT3_PRIV
    let isEcall  := isPriv && dec.csrAddr == 0x000#12
    let isEbreak := isPriv && dec.csrAddr == 0x001#12
    let isMret   := isPriv && dec.csrAddr == 0x302#12

    let irqPend   := isIrqPending s.csrs inp.timerIrq inp.extIrq inp.swIrq
    let trapEntry := irqPend || isEcall || isEbreak
    let trapCause : BitVec 32 :=
      if irqPend then
        if inp.timerIrq then 0x80000007#32
        else if inp.extIrq then 0x8000000B#32
        else if inp.swIrq then 0x80000003#32
        else 0x80000007#32
      else if isEcall then 0x0000000B#32
      else if isEbreak then 0x00000003#32
      else 0#32

    let csrOp := if dec.opcode == OPCODE_SYSTEM then dec.funct3 else 0b000#3
    let csrWdata :=
      if dec.funct3 == FUNCT3_CSRRWI || dec.funct3 == FUNCT3_CSRRSI || dec.funct3 == FUNCT3_CSRRCI
      then dec.uimm else rs1Data
    let csrRdata := readCsr s.csrs dec.csrAddr inp.timerIrq inp.extIrq inp.swIrq

    let loadVal := steerLoad dec.funct3 (aluOut.result.truncate 2) inp.dataIn
    let (regWe, regWrData) : Bool × BitVec 32 :=
      if dec.opcode == OPCODE_R_TYPE || dec.opcode == OPCODE_I_TYPE ||
         dec.opcode == OPCODE_LUI || dec.opcode == OPCODE_AUIPC then
        (true, aluOut.result)
      else if dec.opcode == OPCODE_LOAD then
        (true, loadVal)
      else if dec.opcode == OPCODE_JAL || dec.opcode == OPCODE_JALR then
        (true, s.pc + 4#32)
      else if dec.opcode == OPCODE_SYSTEM && dec.funct3 != FUNCT3_PRIV then
        (true, csrRdata)
      else
        (false, 0#32)

    let nextRegs := if regWe then writeReg s.regs dec.rd regWrData else s.regs
    let nextCsrs := stepCsrs s.csrs false dec.csrAddr csrWdata csrOp
                      trapEntry trapCause s.pc 0#32 isMret
                      inp.timerIrq inp.extIrq inp.swIrq
    let nextPc : BitVec 32 :=
      if trapEntry then s.csrs.mtvec
      else if isMret then s.csrs.mepc
      else if dec.opcode == OPCODE_JAL then s.pc + dec.imm
      else if dec.opcode == OPCODE_JALR then (rs1Data + dec.imm) &&& 0xFFFFFFFE#32
      else if branchTake then s.pc + dec.imm
      else s.pc + 4#32

    { pc := nextPc, regs := nextRegs, csrs := nextCsrs }

/-! ### Architectural Invariants & Theorems -/

/-- Register `x0` is hardwired to 0 regardless of any write operation. -/
theorem x0_always_zero (regs : Array (BitVec 32)) (rd : BitVec 5) (val : BitVec 32) :
    readReg (writeReg regs rd val) 0#5 = 0#32 := by
  simp [readReg]

/-- After any CPU step, reading `x0` still yields 0. -/
theorem step_preserves_x0 (s : Rv32iState) (inp : Rv32iInput) :
    readReg (step s inp).regs 0#5 = 0#32 := by
  simp [readReg]

/-- `JALR` target address always has LSB cleared per RISC-V Base ISA spec. -/
theorem jalr_target_lsb_zero (rs1Val imm : BitVec 32) :
    ((rs1Val + imm) &&& 0xFFFFFFFE#32).getLsbD 0 = false := by
  bv_decide

/-- `LBU` always zero-extends (upper 24 bits are zero) for all byte offsets. -/
theorem steerLoad_lbu_upper_zero (off : BitVec 2) (data : BitVec 32) :
    ((steerLoad 0b100#3 off data) >>> 8) = 0#32 := by
  simp only [steerLoad]; bv_decide

/-- `LHU` always zero-extends (upper 16 bits are zero) for all halfword offsets. -/
theorem steerLoad_lhu_upper_zero (off : BitVec 2) (data : BitVec 32) :
    ((steerLoad 0b101#3 off data) >>> 16) = 0#32 := by
  simp only [steerLoad]; bv_decide

/-- `memWrite` is asserted if and only if the opcode is `OPCODE_STORE`. -/
theorem evalComb_memWrite_iff_store (s : Rv32iState) (inp : Rv32iInput) :
    (evalComb s inp).memWrite = true ↔ (rv32iDecode inp.instr).opcode = OPCODE_STORE := by
  simp [evalComb]

end HackCpuFormal.Rv32i
