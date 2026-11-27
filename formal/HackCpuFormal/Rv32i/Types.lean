namespace HackCpuFormal.Rv32i

-- 7-bit Opcodes matching `rtl/rv32i/rv32i_types.vhd`
def OPCODE_R_TYPE : BitVec 7 := 0b0110011#7
def OPCODE_I_TYPE : BitVec 7 := 0b0010011#7
def OPCODE_LOAD   : BitVec 7 := 0b0000011#7
def OPCODE_STORE  : BitVec 7 := 0b0100011#7
def OPCODE_BRANCH : BitVec 7 := 0b1100011#7
def OPCODE_JAL    : BitVec 7 := 0b1101111#7
def OPCODE_JALR   : BitVec 7 := 0b1100111#7
def OPCODE_LUI    : BitVec 7 := 0b0110111#7
def OPCODE_AUIPC  : BitVec 7 := 0b0010111#7
def OPCODE_SYSTEM : BitVec 7 := 0b1110011#7

-- funct3 for System / CSR
def FUNCT3_PRIV   : BitVec 3 := 0b000#3
def FUNCT3_CSRRW  : BitVec 3 := 0b001#3
def FUNCT3_CSRRS  : BitVec 3 := 0b010#3
def FUNCT3_CSRRC  : BitVec 3 := 0b011#3
def FUNCT3_CSRRWI : BitVec 3 := 0b101#3
def FUNCT3_CSRRSI : BitVec 3 := 0b110#3
def FUNCT3_CSRRCI : BitVec 3 := 0b111#3

-- Machine-Mode CSR Addresses
def CSR_MSTATUS  : BitVec 12 := 0x300#12
def CSR_MISA     : BitVec 12 := 0x301#12
def CSR_MIE      : BitVec 12 := 0x304#12
def CSR_MTVEC    : BitVec 12 := 0x305#12
def CSR_MSCRATCH : BitVec 12 := 0x340#12
def CSR_MEPC     : BitVec 12 := 0x341#12
def CSR_MCAUSE   : BitVec 12 := 0x342#12
def CSR_MTVAL    : BitVec 12 := 0x343#12
def CSR_MIP      : BitVec 12 := 0x344#12

-- funct3 for ALU I-type / R-type
def FUNCT3_ADD_SUB : BitVec 3 := 0b000#3
def FUNCT3_SLL     : BitVec 3 := 0b001#3
def FUNCT3_SLT     : BitVec 3 := 0b010#3
def FUNCT3_SLTU    : BitVec 3 := 0b011#3
def FUNCT3_XOR     : BitVec 3 := 0b100#3
def FUNCT3_SRL_SRA : BitVec 3 := 0b101#3
def FUNCT3_OR      : BitVec 3 := 0b110#3
def FUNCT3_AND     : BitVec 3 := 0b111#3

-- funct3 for Branch
def FUNCT3_BEQ  : BitVec 3 := 0b000#3
def FUNCT3_BNE  : BitVec 3 := 0b001#3
def FUNCT3_BLT  : BitVec 3 := 0b100#3
def FUNCT3_BGE  : BitVec 3 := 0b101#3
def FUNCT3_BLTU : BitVec 3 := 0b110#3
def FUNCT3_BGEU : BitVec 3 := 0b111#3

-- 4-bit ALU Control Signals
def ALU_ADD    : BitVec 4 := 0b0000#4
def ALU_SUB    : BitVec 4 := 0b0001#4
def ALU_SLL    : BitVec 4 := 0b0010#4
def ALU_SLT    : BitVec 4 := 0b0011#4
def ALU_SLTU   : BitVec 4 := 0b0100#4
def ALU_XOR    : BitVec 4 := 0b0101#4
def ALU_SRL    : BitVec 4 := 0b0110#4
def ALU_SRA    : BitVec 4 := 0b0111#4
def ALU_OR     : BitVec 4 := 0b1000#4
def ALU_AND    : BitVec 4 := 0b1001#4
def ALU_COPY_B : BitVec 4 := 0b1010#4
def ALU_COPY_A : BitVec 4 := 0b1011#4

structure DecodedRv32i where
  opcode  : BitVec 7
  rd      : BitVec 5
  funct3  : BitVec 3
  rs1     : BitVec 5
  rs2     : BitVec 5
  funct7  : BitVec 7
  imm     : BitVec 32
  csrAddr : BitVec 12
  uimm    : BitVec 32
  deriving Repr, BEq, DecidableEq

structure CsrState where
  mstatus  : BitVec 32 := 0#32
  mie      : BitVec 32 := 0#32
  mtvec    : BitVec 32 := 0#32
  mscratch : BitVec 32 := 0#32
  mepc     : BitVec 32 := 0#32
  mcause   : BitVec 32 := 0#32
  mtval    : BitVec 32 := 0#32
  deriving Repr, BEq, DecidableEq

structure Rv32iState where
  pc   : BitVec 32 := 0#32
  regs : Array (BitVec 32) := Array.replicate 32 0#32
  csrs : CsrState := {}
  deriving Repr, BEq

def readReg (regs : Array (BitVec 32)) (addr : BitVec 5) : BitVec 32 :=
  if addr == 0#5 then 0#32 else regs.getD addr.toNat 0#32

def writeReg (regs : Array (BitVec 32)) (addr : BitVec 5) (val : BitVec 32) : Array (BitVec 32) :=
  if addr == 0#5 then regs else regs.set! addr.toNat val

structure Rv32iInput where
  instr    : BitVec 32
  dataIn   : BitVec 32
  reset    : Bool
  timerIrq : Bool := false
  extIrq   : Bool := false
  swIrq    : Bool := false
  deriving Repr, BEq, DecidableEq

structure Rv32iOutput where
  pcOut    : BitVec 32
  dataAddr : BitVec 32
  dataOut  : BitVec 32
  memWrite : Bool
  deriving Repr, BEq, DecidableEq

end HackCpuFormal.Rv32i
