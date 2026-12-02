import HackCpuFormal.Common.Prng
import HackCpuFormal.Rv32i.Alu
import HackCpuFormal.Rv32i.Decode
import HackCpuFormal.Rv32i.Csrs
import HackCpuFormal.Rv32i.Cpu

namespace HackCpuFormal.Rv32i

open HackCpuFormal.Common

/-- Generate golden vectors for `rtl/rv32i/rv32i_alu.vhd`.
    Format: `<a_hex8> <b_hex8> <op_hex1> <expRes_hex8> <expZero>` -/
def genAluVectors : List String := Id.run do
  let mut lines : Array String := #[]
  let bVals := [0x00000000#32, 0x00000001#32, 0x0000001F#32, 0x00000020#32,
                0x7FFFFFFF#32, 0x80000000#32, 0xFFFFFFFF#32, 0xA5A55A5A#32]
  for opNat in [:16] do
    let op := BitVec.ofNat 4 opNat
    for a in bVals do
      for b in bVals do
        let r := rv32iAlu a b op
        lines := lines.push s!"{bvToHex a} {bvToHex b} {bvToHex op} {bvToHex r.result} {boolToBit r.zero}"
  let mut g := Prng.init 0x321A1001
  for _ in [:512] do
    let (a, g1) := g.nextBv32
    let (b, g2) := g1.nextBv32
    let (opNat, g3) := g2.nextNat 16
    g := g3
    let op := BitVec.ofNat 4 opNat
    let r := rv32iAlu a b op
    lines := lines.push s!"{bvToHex a} {bvToHex b} {bvToHex op} {bvToHex r.result} {boolToBit r.zero}"
  return lines.toList

/-- Generate golden vectors for `rtl/rv32i/rv32i_decode.vhd`.
    Format: `<inst_hex8> <op_bin7> <rd_bin5> <f3_bin3> <rs1_bin5> <rs2_bin5> <f7_bin7> <imm_hex8> <csr_hex3> <uimm_hex8>` -/
def genDecodeVectors : List String := Id.run do
  let mut insts : Array (BitVec 32) := #[]
  let opcodes := [OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE,
                  OPCODE_BRANCH, OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC,
                  OPCODE_SYSTEM, 0b0001111#7, 0#7] -- includes FENCE (MISC-MEM)
  insts := insts.push encFence
  -- Boundary patterns across all opcodes (sign bit 0/1, all-ones, alternating)
  let upperPatterns : List (BitVec 25) :=
    [0x0000000#25, 0x0000001#25, 0x0FFFFFF#25, 0x1000000#25, 0x1FFFFFF#25, 0x1555555#25, 0x0AAAAAA#25]
  for op in opcodes do
    for up in upperPatterns do
      insts := insts.push (up ++ op)
  -- Random instructions with valid opcodes
  let mut g := Prng.init 0x321DEC0D
  for _ in [:512] do
    let (w, g1) := g.nextBv32
    let (idx, g2) := g1.nextNat opcodes.length
    g := g2
    let op := opcodes.getD idx OPCODE_I_TYPE
    insts := insts.push ((w.extractLsb' 7 25) ++ op)
  let mut lines : Array String := #[]
  for inst in insts do
    let d := rv32iDecode inst
    lines := lines.push
      s!"{bvToHex inst} {bvToBin d.opcode} {bvToBin d.rd} {bvToBin d.funct3} {bvToBin d.rs1} {bvToBin d.rs2} {bvToBin d.funct7} {bvToHex d.imm} {bvToHex d.csrAddr} {bvToHex d.uimm}"
  return lines.toList

/-- Input bundle for standalone `rtl/rv32i/rv32i_csrs.vhd` differential testing. -/
private structure CsrUnitVec where
  reset      : Bool := false
  timerIrq   : Bool := false
  extIrq     : Bool := false
  swIrq      : Bool := false
  csrOp      : BitVec 3 := 0#3
  csrAddr    : BitVec 12 := 0#12
  csrWdata   : BitVec 32 := 0#32
  trapEntry  : Bool := false
  trapCause  : BitVec 32 := 0#32
  trapPc     : BitVec 32 := 0#32
  trapVal    : BitVec 32 := 0#32
  trapReturn : Bool := false

/-- Generate cycle-accurate golden vectors for `rtl/rv32i/rv32i_csrs.vhd`.
    Format: `<rst> <tIrq> <eIrq> <sIrq> <csrOp_bin3> <csrAddr_hex3> <csrWdata_hex8> <trapEntry> <trapCause_hex8> <trapPc_hex8> <trapVal_hex8> <trapRet> <expRdata_hex8> <expIrqPend> <expIrqCause_hex8> <expMtvec_hex8> <expMepc_hex8>` -/
def genCsrsVectors : List String := Id.run do
  let mut vecs : Array CsrUnitVec := #[]
  let push (v : CsrUnitVec) (arr : Array CsrUnitVec) := arr.push v

  -- 1. Reset cycles
  vecs := push { reset := true } vecs
  vecs := push { reset := true, csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSTATUS, csrWdata := 0xFFFFFFFF#32 } vecs

  -- 2. Read/Write across all 9 architectural CSRs + unmapped addresses
  let csrAddrs := [CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH,
                   CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP, 0x000#12, 0xFFF#12]
  for addr in csrAddrs do
    vecs := push { csrOp := FUNCT3_CSRRW,  csrAddr := addr, csrWdata := 0xA5A55A5A#32 } vecs
    vecs := push { csrOp := 0#3,           csrAddr := addr } vecs
    vecs := push { csrOp := FUNCT3_CSRRS,  csrAddr := addr, csrWdata := 0x0000FFFF#32 } vecs
    vecs := push { csrOp := FUNCT3_CSRRC,  csrAddr := addr, csrWdata := 0x00FF00FF#32 } vecs
    vecs := push { csrOp := FUNCT3_CSRRWI, csrAddr := addr, csrWdata := 0x0000001F#32 } vecs
    vecs := push { csrOp := FUNCT3_CSRRSI, csrAddr := addr, csrWdata := 0x00000008#32 } vecs
    vecs := push { csrOp := FUNCT3_CSRRCI, csrAddr := addr, csrWdata := 0x00000008#32 } vecs

  -- 3. Exhaustive 2^7 combinations of (mstatus.MIE, mie.{MTIE,MEIE,MSIE}, timerIrq, extIrq, swIrq)
  for mask in [:128] do
    let gMie := (mask &&& 1) != 0
    let mtie := (mask &&& 2) != 0
    let meie := (mask &&& 4) != 0
    let msie := (mask &&& 8) != 0
    let tIrq := (mask &&& 16) != 0
    let eIrq := (mask &&& 32) != 0
    let sIrq := (mask &&& 64) != 0
    let mstatusVal : BitVec 32 := if gMie then 0x00000008#32 else 0x00000000#32
    let mieVal : BitVec 32 :=
      (if mtie then (1#32 <<< 7) else 0#32) |||
      (if meie then (1#32 <<< 11) else 0#32) |||
      (if msie then (1#32 <<< 3) else 0#32)
    vecs := push { csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSTATUS, csrWdata := mstatusVal } vecs
    vecs := push { csrOp := FUNCT3_CSRRW, csrAddr := CSR_MIE,     csrWdata := mieVal } vecs
    vecs := push { csrAddr := CSR_MIP, timerIrq := tIrq, extIrq := eIrq, swIrq := sIrq } vecs

  -- 4. Trap entry & MRET stack transitions (MIE -> MPIE -> MIE) + priority over concurrent csrOp
  vecs := push { csrOp := FUNCT3_CSRRW, csrAddr := CSR_MTVEC,   csrWdata := 0x00000100#32 } vecs
  vecs := push { csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSTATUS, csrWdata := 0x00000008#32 } vecs
  vecs := push { trapEntry := true, trapCause := 0x80000007#32, trapPc := 0x00000044#32, trapVal := 0xCAFEBABE#32,
                 csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSCRATCH, csrWdata := 0xDEADBEEF#32 } vecs
  vecs := push { csrAddr := CSR_MSTATUS } vecs
  vecs := push { csrAddr := CSR_MEPC } vecs
  vecs := push { csrAddr := CSR_MCAUSE } vecs
  vecs := push { csrAddr := CSR_MTVAL } vecs
  vecs := push { csrAddr := CSR_MSCRATCH } vecs
  vecs := push { trapReturn := true, csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSCRATCH, csrWdata := 0x11111111#32 } vecs
  vecs := push { csrAddr := CSR_MSTATUS } vecs
  -- 4b. Simultaneous trapEntry + trapReturn (verifies trapEntry has strict priority over trapReturn)
  vecs := push { csrOp := FUNCT3_CSRRW, csrAddr := CSR_MSTATUS, csrWdata := 0x00000008#32 } vecs
  vecs := push { trapEntry := true, trapReturn := true,
                 trapCause := 0x8000000B#32, trapPc := 0x00000088#32, trapVal := 0x12345678#32 } vecs
  vecs := push { csrAddr := CSR_MSTATUS } vecs
  vecs := push { csrAddr := CSR_MEPC } vecs
  vecs := push { csrAddr := CSR_MCAUSE } vecs

  -- 5. Seeded random CSR operations (512 cycles, including simultaneous trapEntry + trapReturn)
  let mut g := Prng.init 0xC5200001
  for idx in [:512] do
    let (addrIdx, g1) := g.nextNat csrAddrs.length
    let (opNat, g2) := g1.nextNat 8
    let (wdata, g3) := g2.nextBv32
    let (flags, g4) := g3.nextNat 64
    g := g4
    let addr := csrAddrs.getD addrIdx CSR_MSCRATCH
    let rst := (idx == 200) || (idx == 400)
    let tEntry := (flags &&& 1) != 0 && !rst
    let tRet := ((flags &&& 2) != 0) && !rst
    vecs := push {
      reset := rst
      timerIrq := (flags &&& 4) != 0
      extIrq := (flags &&& 8) != 0
      swIrq := (flags &&& 16) != 0
      csrOp := BitVec.ofNat 3 opNat
      csrAddr := addr
      csrWdata := wdata
      trapEntry := tEntry
      trapCause := wdata
      trapPc := wdata &&& 0xFFFFFFFC#32
      trapVal := wdata
      trapReturn := tRet
    } vecs

  let mut csrs : CsrState := {}
  let mut lines : Array String := #[]
  for v in vecs do
    let rdata := readCsr csrs v.csrAddr v.timerIrq v.extIrq v.swIrq
    let pend  := isIrqPending csrs v.timerIrq v.extIrq v.swIrq
    let cause := selectIrqCause csrs v.timerIrq v.extIrq v.swIrq
    lines := lines.push
      s!"{boolToBit v.reset} {boolToBit v.timerIrq} {boolToBit v.extIrq} {boolToBit v.swIrq} {bvToBin v.csrOp} {bvToHex v.csrAddr} {bvToHex v.csrWdata} {boolToBit v.trapEntry} {bvToHex v.trapCause} {bvToHex v.trapPc} {bvToHex v.trapVal} {boolToBit v.trapReturn} {bvToHex rdata} {boolToBit pend} {bvToHex cause} {bvToHex csrs.mtvec} {bvToHex csrs.mepc}"
    csrs := stepCsrs csrs v.reset v.csrAddr v.csrWdata v.csrOp
              v.trapEntry v.trapCause v.trapPc v.trapVal v.trapReturn
              v.timerIrq v.extIrq v.swIrq
  return lines.toList

/-- Generate cycle-accurate golden trace for `rtl/rv32i/rv32i_cpu.vhd`.
    Format: `<rst> <tIrq> <eIrq> <sIrq> <instr_hex8> <dataIn_hex8> <expPc_hex8> <expAddr_hex8> <expDataOut_hex8> <expMemW> <expMemWstrb_bin4>` -/
def genCpuTrace : List String := Id.run do
  let mut inputs : Array Rv32iInput := #[]
  let push (rst : Bool) (instr : BitVec 32) (dataIn : BitVec 32 := 0#32)
      (tIrq eIrq sIrq : Bool := false) (arr : Array Rv32iInput) :=
    arr.push { instr := instr, dataIn := dataIn, reset := rst,
               timerIrq := tIrq, extIrq := eIrq, swIrq := sIrq }
  let observe (reg : BitVec 5) (arr : Array Rv32iInput) :=
    push false (encS 0#12 reg 0#5 0b010#3) 0#32 false false false arr

  -- 1. Reset (including reset=1 while instr is SW to verify memWrite/memWstrb suppression)
  inputs := push true 0#32 0#32 false false false inputs
  inputs := push true (encS 0#12 1#5 0#5 0b010#3) 0#32 false false false inputs

  -- 2. x0 hardwired-zero invariant check
  inputs := push false (encI 0x7FF#12 0#5 FUNCT3_ADD_SUB 0#5 OPCODE_I_TYPE) 0#32 false false false inputs -- ADDI x0, x0, 2047
  inputs := observe 0#5 inputs

  -- 3. LUI / AUIPC / I-type boundary arithmetic & shifts
  inputs := push false (encU 0x80000#20 1#5 OPCODE_LUI) 0#32 false false false inputs   -- x1 = 0x80000000
  inputs := push false (encI 0xFFF#12 1#5 FUNCT3_ADD_SUB 2#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x2 = 0x7FFFFFFF
  inputs := push false (encI 0xFFF#12 0#5 FUNCT3_ADD_SUB 3#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x3 = 0xFFFFFFFF
  inputs := push false (encU 0x00001#20 4#5 OPCODE_AUIPC) 0#32 false false false inputs -- x4 = pc + 0x1000
  inputs := observe 1#5 inputs
  inputs := observe 2#5 inputs
  inputs := observe 3#5 inputs
  inputs := observe 4#5 inputs

  -- I-type logical/compare/shift (SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
  inputs := push false (encI 0x000#12 1#5 FUNCT3_SLT 5#5 OPCODE_I_TYPE) 0#32 false false false inputs  -- SLTI x5, x1(neg), 0 -> 1
  inputs := push false (encI 0x000#12 1#5 FUNCT3_SLTU 6#5 OPCODE_I_TYPE) 0#32 false false false inputs -- SLTIU x6, x1, 0 -> 0
  inputs := push false (encI 0x555#12 3#5 FUNCT3_XOR 7#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x01F#12 1#5 FUNCT3_SRL_SRA 8#5 OPCODE_I_TYPE) 0#32 false false false inputs -- SRLI 31 -> 1
  inputs := push false (encI 0x41F#12 1#5 FUNCT3_SRL_SRA 9#5 OPCODE_I_TYPE) 0#32 false false false inputs -- SRAI 31 -> 0xFFFFFFFF
  inputs := push false (encI 0x01F#12 8#5 FUNCT3_SLL 10#5 OPCODE_I_TYPE) 0#32 false false false inputs    -- SLLI 31 -> 0x80000000
  for r in [5#5, 6#5, 7#5, 8#5, 9#5, 10#5] do
    inputs := observe r inputs

  -- 4. All R-type operations on boundary operands (x1=0x80000000, x2=0x7FFFFFFF)
  let rSpecs : List (BitVec 7 × BitVec 3) :=
    [(0b0000000#7, FUNCT3_ADD_SUB), (0b0100000#7, FUNCT3_ADD_SUB),
     (0b0000000#7, FUNCT3_SLL), (0b0000000#7, FUNCT3_SLT), (0b0000000#7, FUNCT3_SLTU),
     (0b0000000#7, FUNCT3_XOR), (0b0000000#7, FUNCT3_SRL_SRA), (0b0100000#7, FUNCT3_SRL_SRA),
     (0b0000000#7, FUNCT3_OR), (0b0000000#7, FUNCT3_AND)]
  for (f7, f3) in rSpecs do
    inputs := push false (encR f7 2#5 1#5 f3 11#5) 0#32 false false false inputs
    inputs := observe 11#5 inputs
  -- Non-RV32I funct7 (e.g. M-extension MUL funct7=0000001) and reserved encodings must be strict NOPs (RE-02/RE-03)
  inputs := push false (encR 0b0000001#7 2#5 1#5 FUNCT3_ADD_SUB 11#5) 0#32 false false false inputs
  inputs := observe 11#5 inputs
  -- Read non-zero CSR_MISA (0x40000100) with reserved funct3=100: x11 must NOT become 0x40000100
  inputs := push false (encCsr CSR_MISA 1#5 0b100#3 11#5) 0#32 false false false inputs
  inputs := observe 11#5 inputs
  -- Invalid I-type shifts (SLLI funct7=0x20/0x01, SRLI funct7=0x01)
  inputs := push false (encI 0x401#12 1#5 FUNCT3_SLL 11#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observe 11#5 inputs
  inputs := push false (encI 0x021#12 1#5 FUNCT3_SRL_SRA 11#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observe 11#5 inputs
  -- Invalid LOAD funct3 (011, 110, 111) with non-zero dataIn
  for lf3 in [0b011#3, 0b110#3, 0b111#3] do
    inputs := push false (encI 0#12 0#5 lf3 11#5 OPCODE_LOAD) 0xDEADBEEF#32 false false false inputs
    inputs := observe 11#5 inputs
  -- Invalid JALR funct3=001 and invalid BRANCH funct3=010/011
  inputs := push false (encI 0x010#12 0#5 0b001#3 11#5 OPCODE_JALR) 0#32 false false false inputs
  inputs := observe 11#5 inputs
  inputs := push false (encB 0x010#13 1#5 1#5 0b010#3) 0#32 false false false inputs
  inputs := push false (encB 0x010#13 1#5 1#5 0b011#3) 0#32 false false false inputs
  -- Invalid PRIV (ECALL/EBREAK/MRET with non-zero rd or rs1 individually, and unknown PRIV imm=0x102) (RE2-01)
  inputs := push false (encCsr 0x000#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- ECALL rs1!=0
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- ECALL rd!=0
  inputs := push false (encCsr 0x001#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- EBREAK rs1!=0
  inputs := push false (encCsr 0x001#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- EBREAK rd!=0
  inputs := push false (encCsr 0x302#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET rs1!=0
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- MRET rd!=0
  inputs := push false (encCsr 0x102#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- unknown PRIV imm

  -- 5. Sub-word Loads (LB, LBU, LH, LHU, LW) and Sub-word Stores (SB, SH, SW) across byte offsets 0..3
  -- Include both positive and negative byte-0 values to verify sign extension on LB at offset 0.
  for sampleWord in [0x817F8001#32, 0x01807F81#32] do
    for off in [0#12, 1#12, 2#12, 3#12] do
      for f3 in [0b000#3, 0b100#3, 0b001#3, 0b101#3, 0b010#3] do
        inputs := push false (encI off 0#5 f3 12#5 OPCODE_LOAD) sampleWord false false false inputs
        inputs := observe 12#5 inputs
  -- Sub-word Stores (SB, SH, SW) with non-zero upper bytes in rs2 (x7 = 0xFFFFFAAA)
  for off in [0#12, 1#12, 2#12, 3#12] do
    inputs := push false (encS off 7#5 0#5 0b000#3) 0#32 false false false inputs -- SB
  for off in [0#12, 2#12] do
    inputs := push false (encS off 7#5 0#5 0b001#3) 0#32 false false false inputs -- SH
  inputs := push false (encS 0#12 7#5 0#5 0b010#3) 0#32 false false false inputs   -- SW

  -- 6. Branches (BEQ, BNE, BLT, BGE, BLTU, BGEU) on signed/unsigned boundaries (x1=0x80000000, x2=0x7FFFFFFF)
  for f3 in [FUNCT3_BEQ, FUNCT3_BNE, FUNCT3_BLT, FUNCT3_BGE, FUNCT3_BLTU, FUNCT3_BGEU] do
    inputs := push false (encB 0x0010#13 2#5 1#5 f3) 0#32 false false false inputs
    inputs := push false (encB 0x1FF8#13 1#5 1#5 f3) 0#32 false false false inputs -- negative offset

  -- 7. JAL, JALR (odd target address LSB masking + same-register rd == rs1 hazard), and FENCE
  inputs := push false (encJ 0x000100#21 13#5) 0#32 false false false inputs
  inputs := observe 13#5 inputs
  inputs := push false (encI 0x005#12 0#5 0b000#3 14#5 OPCODE_JALR) 0#32 false false false inputs -- target = 5 & ~1 = 4
  inputs := observe 14#5 inputs
  inputs := push false (encI 0x004#12 14#5 0b000#3 14#5 OPCODE_JALR) 0#32 false false false inputs -- JALR x14, 4(x14)
  inputs := observe 14#5 inputs
  inputs := push false (encFence) 0#32 false false false inputs -- FENCE (NOP)

  -- 8. Zicsr (including atomic CSRRW rd == rs1), MISA read-only, Trap/IRQ Preemption & Priority
  inputs := push false (encCsr CSR_MTVEC 4#5 FUNCT3_CSRRW 15#5) 0#32 false false false inputs   -- mtvec = x4
  inputs := push false (encCsr CSR_MSCRATCH 1#5 FUNCT3_CSRRW 15#5) 0#32 false false false inputs
  -- Atomic swap CSRRW x2, mscratch, x2 (rd == rs1)
  inputs := push false (encCsr CSR_MSCRATCH 2#5 FUNCT3_CSRRW 2#5) 0#32 false false false inputs
  inputs := observe 2#5 inputs
  inputs := push false (encCsr CSR_MSCRATCH 0#5 FUNCT3_CSRRS 15#5) 0#32 false false false inputs
  inputs := observe 15#5 inputs
  inputs := push false (encCsr CSR_MISA 3#5 FUNCT3_CSRRW 16#5) 0#32 false false false inputs    -- attempt write MISA
  inputs := push false (encCsr CSR_MISA 0#5 FUNCT3_CSRRS 16#5) 0#32 false false false inputs    -- still 0x40000100
  inputs := observe 16#5 inputs

  -- 8a. Interrupt preemption without side effects (during ADDI and during SW)
  inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) 0#32 false false false inputs -- mstatus.MIE = 1
  inputs := push false (encI 0x080#12 0#5 FUNCT3_ADD_SUB 17#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MIE 17#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs        -- mie = MTIE (bit 7)
  -- Timer IRQ arrives while instruction is SW (memWrite/memWstrb must be suppressed!)
  inputs := push false (encS 0#12 1#5 0#5 0b010#3) 0#32 true false false inputs
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 18#5) 0#32 false false false inputs
  inputs := observe 18#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs         -- MRET
  -- Timer IRQ arrives while instruction is ADDI x21, x0, 0x123 (x21 must NOT be written!)
  inputs := push false (encI 0x123#12 0#5 FUNCT3_ADD_SUB 21#5 OPCODE_I_TYPE) 0#32 true false false inputs
  inputs := observe 21#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs         -- MRET

  -- 8b. Masked IRQ Priority: mie = MEIE only (bit 11 = 0x800), but BOTH timerIrq=1 and extIrq=1 asserted
  -- Must record mcause = 0x8000000B (MEI), NOT 0x80000007 (masked MTI)!
  inputs := push false (encU 0x00001#20 17#5 OPCODE_LUI) 0#32 false false false inputs             -- x17 = 0x1000
  inputs := push false (encI 0x001#12 17#5 FUNCT3_SRL_SRA 17#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x17 = 0x0800
  inputs := push false (encCsr CSR_MIE 17#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs        -- mie = 0x0800 (MEIE)
  inputs := push false (encI 0#12 0#5 FUNCT3_ADD_SUB 0#5 OPCODE_I_TYPE) 0#32 true true false inputs -- timerIrq=1 & extIrq=1
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 22#5) 0#32 false false false inputs
  inputs := observe 22#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs         -- MRET

  -- 8c. Simultaneous enabled MEI + MSI + MTI priority (MEI > MSI > MTI)
  inputs := push false (encI 0x088#12 17#5 FUNCT3_OR 17#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x17 = 0x0888
  inputs := push false (encCsr CSR_MIE 17#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs            -- mie = MEIE|MTIE|MSIE
  inputs := push false (encI 0#12 0#5 FUNCT3_ADD_SUB 0#5 OPCODE_I_TYPE) 0#32 true true true inputs     -- all 3 IRQs -> MEI (11)
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 23#5) 0#32 false false false inputs
  inputs := observe 23#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs             -- MRET
  inputs := push false (encI 0#12 0#5 FUNCT3_ADD_SUB 0#5 OPCODE_I_TYPE) 0#32 true false true inputs    -- MTI + MSI -> MSI (3)
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 24#5) 0#32 false false false inputs
  inputs := observe 24#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs             -- MRET

  -- 8d. ECALL & EBREAK
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 19#5) 0#32 false false false inputs
  inputs := observe 19#5 inputs
  inputs := push false (encCsr 0x001#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 20#5) 0#32 false false false inputs
  inputs := observe 20#5 inputs

  -- 9. Seeded random RV32I+Zicsr+IRQ full-ISA stress sequence (4,000 cycles, independent f3 & imm,
  --    periodic MIE/mie re-enable for RE-01 interrupt preemption coverage, and ~1/13 reserved-encoding fuzzing for RE-03)
  let csrAddrs : List (BitVec 12) :=
    [CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH, CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP]
  let validOpcodes : List (BitVec 7) :=
    [OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE, OPCODE_BRANCH,
     OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC, OPCODE_SYSTEM, 0b0001111#7]
  let mut g := Prng.init 0x321C9001
  for idx in [:4000] do
    let (kind, g1) := g.nextNat 13
    let (r1n, g2) := g1.nextNat 32
    let (r2n, g3) := g2.nextNat 32
    let (rdn, g4) := g3.nextNat 32
    let (f3n, g5) := g4.nextNat 8
    let (immW, g6) := g5.nextBv32
    let (dataIn, g7) := g6.nextBv32
    let (irqBits, g8) := g7.nextNat 12
    g := g8
    let rst := (idx % 500 == 499)
    let sub64 := idx % 64
    let sub16 := idx % 16
    if rst then
      inputs := push true (encS 0#12 1#5 0#5 0b010#3) dataIn false false false inputs
    else if sub64 == 0 then
      inputs := push false (encU 0x00001#20 9#5 OPCODE_LUI) dataIn false false false inputs -- x9 = 0x1000
    else if sub64 == 1 then
      inputs := push false (encCsr CSR_MTVEC 9#5 FUNCT3_CSRRW 0#5) dataIn false false false inputs -- mtvec = 0x1000
    else if sub64 == 2 then
      inputs := push false (encI 0x888#12 9#5 FUNCT3_ADD_SUB 9#5 OPCODE_I_TYPE) dataIn false false false inputs -- x9 = 0x888
    else if sub64 == 3 then
      inputs := push false (encCsr CSR_MIE 9#5 FUNCT3_CSRRS 0#5) dataIn false false false inputs -- mie |= MEIE|MTIE|MSIE
    else if sub16 == 4 then
      inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) dataIn false false false inputs -- mstatus.MIE = 1
    else
      let r1 := BitVec.ofNat 5 r1n
      let r2 := BitVec.ofNat 5 r2n
      let rd := BitVec.ofNat 5 rdn
      let f3 := BitVec.ofNat 3 f3n
      let inst : BitVec 32 :=
        match kind with
        | 0 =>
          let imm12 := if f3 == FUNCT3_SRL_SRA && (immW.toNat % 2 == 1)
                       then (immW.truncate 12) ||| 0x400#12
                       else (immW.truncate 12) &&& 0xBFF#12
          encI imm12 r1 f3 rd OPCODE_I_TYPE
        | 1 => encR (if (immW.toNat &&& 1) == 1 then 0b0100000#7 else 0#7) r2 r1 f3 rd
        | 2 =>
          let lf3 := match f3n % 5 with
                     | 0 => 0b000#3 | 1 => 0b001#3 | 2 => 0b010#3 | 3 => 0b100#3 | _ => 0b101#3
          encI (immW.truncate 12) r1 lf3 rd OPCODE_LOAD
        | 3 => encS (immW.truncate 12) r2 r1 (BitVec.ofNat 3 (f3n % 3))
        | 4 =>
          let bf3 := match f3n % 6 with
                     | 0 => FUNCT3_BEQ | 1 => FUNCT3_BNE | 2 => FUNCT3_BLT
                     | 3 => FUNCT3_BGE | 4 => FUNCT3_BLTU | _ => FUNCT3_BGEU
          encB ((immW.truncate 13) &&& 0x1FFE#13) r2 r1 bf3
        | 5 => encU (immW.truncate 20) rd OPCODE_LUI
        | 6 => encU (immW.truncate 20) rd OPCODE_AUIPC
        | 7 => encJ ((immW.truncate 21) &&& 0x1FFFFE#21) rd
        | 8 => encI (immW.truncate 12) r1 0b000#3 rd OPCODE_JALR
        | 9 =>
          let cAddr := csrAddrs.getD (immW.toNat % csrAddrs.length) CSR_MSCRATCH
          let cf3 := match f3n % 6 with
                     | 0 => FUNCT3_CSRRW | 1 => FUNCT3_CSRRS | 2 => FUNCT3_CSRRC
                     | 3 => FUNCT3_CSRRWI | 4 => FUNCT3_CSRRSI | _ => FUNCT3_CSRRCI
          encCsr cAddr r1 cf3 rd
        | 10 =>
          let pImm := match f3n % 3 with
                      | 0 => 0x000#12 | 1 => 0x001#12 | _ => 0x302#12
          encCsr pImm 0#5 FUNCT3_PRIV 0#5
        | 11 => encFence
        | _ => -- Valid opcode + random upper 25 bits (fuzzes reserved funct3/funct7/PRIV encodings)
          let op := validOpcodes.getD (r1n % validOpcodes.length) OPCODE_R_TYPE
          (immW.extractLsb' 7 25) ++ op
      let tIrq := (irqBits == 1) || (irqBits == 4)
      let eIrq := (irqBits == 2) || (irqBits == 4)
      let sIrq := (irqBits == 3) || (irqBits == 4)
      inputs := push false inst dataIn tIrq eIrq sIrq inputs

  let mut st : Rv32iState := {}
  let mut lines : Array String := #[]
  for inp in inputs do
    let out := evalComb st inp
    lines := lines.push
      s!"{boolToBit inp.reset} {boolToBit inp.timerIrq} {boolToBit inp.extIrq} {boolToBit inp.swIrq} {bvToHex inp.instr} {bvToHex inp.dataIn} {bvToHex out.pcOut} {bvToHex out.dataAddr} {bvToHex out.dataOut} {boolToBit out.memWrite} {bvToBin out.memWstrb}"
    st := step st inp
  return lines.toList

end HackCpuFormal.Rv32i
