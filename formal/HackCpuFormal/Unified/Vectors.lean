import HackCpuFormal.Common.Prng
import HackCpuFormal.Hack.Vectors
import HackCpuFormal.Rv32i.Vectors
import HackCpuFormal.Unified.ModeDetector
import HackCpuFormal.Unified.Cpu

namespace HackCpuFormal.Unified

open HackCpuFormal.Common
open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-- Generate cycle-accurate golden vectors for `rtl/unified/auto_mode_detector.vhd`.
    Format: `<rst> <firstInstr_hex8> <expIsRiscvMode>` -/
def genModeDetVectors : List String := Id.run do
  let mut inputs : Array (Bool × BitVec 32) := #[]
  let push (rst : Bool) (instr : BitVec 32) (arr : Array (Bool × BitVec 32)) :=
    arr.push (rst, instr)

  let rvOpcodes : List (BitVec 7) :=
    [OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE, OPCODE_BRANCH,
     OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC, OPCODE_SYSTEM]
  let hackEntries : List (BitVec 32) :=
    [(mkAInstr 15#15).zeroExtend 32,
     (mkAInstr 16384#15).zeroExtend 32,
     (mkAInstr 256#15).zeroExtend 32,
     (mkCInstr false 0b101010#6 0b000#3 0b111#3).zeroExtend 32] -- 0;JMP

  -- 1. Boot with each of the 10 RV32I+Zicsr opcodes, then verify latch holds across Hack words
  for op in rvOpcodes do
    let rvWord : BitVec 32 := 0x00100000#25 ++ op
    inputs := push true  0x00000000#32 inputs
    inputs := push false rvWord inputs
    for hWord in hackEntries do
      inputs := push false hWord inputs

  -- 2. Boot with each canonical Hack entry word, then verify latch holds across RV32I words
  for hWord in hackEntries do
    inputs := push true  0xFFFFFFFF#32 inputs
    inputs := push false hWord inputs
    for op in rvOpcodes do
      inputs := push false (0x00000000#25 ++ op) inputs

  -- 3. Exhaustive 128 7-bit opcodes on cycle 0 after reset
  for opNat in [:128] do
    let op := BitVec.ofNat 7 opNat
    inputs := push true  0#32 inputs
    inputs := push false (0#25 ++ op) inputs
    inputs := push false 0x00004000#32 inputs
    inputs := push false 0x00000013#32 inputs

  -- 4. Seeded random multi-cycle sequences with periodic resets (256 cycles)
  let mut g := Prng.init 0xA070DE70
  for idx in [:256] do
    let (w, g') := g.nextBv32
    g := g'
    let rst := (idx % 8 == 0)
    inputs := push rst w inputs

  let mut st : ModeDetState := {}
  let mut lines : Array String := #[]
  for (rst, instr) in inputs do
    let mode := evalMode st instr
    lines := lines.push s!"{boolToBit rst} {bvToHex instr} {boolToBit mode.toBool}"
    st := stepModeDet st rst instr
  return lines.toList

/-- Generate cycle-accurate golden trace for `rtl/unified/unified_cpu.vhd`.
    Covers: (A) RV32I auto-detect + RV32I/Zicsr execution, and (B) Hack auto-detect + Hack 16-bit execution.
    Format: `<rst> <tIrq> <eIrq> <sIrq> <instr_hex8> <dataIn_hex8> <expMode> <expPc_hex8> <expAddr_hex8> <expDataOut_hex8> <expMemW> <expMemWstrb_bin4>` -/
def genUnifiedTrace : List String := Id.run do
  let mut inputs : Array UnifiedInput := #[]
  let push (rst : Bool) (instr : BitVec 32) (dataIn : BitVec 32 := 0#32)
      (tIrq eIrq sIrq : Bool := false) (arr : Array UnifiedInput) :=
    arr.push { instr := instr, dataIn := dataIn, reset := rst,
               timerIrq := tIrq, extIrq := eIrq, swIrq := sIrq }
  let observeRv (reg : BitVec 5) (arr : Array UnifiedInput) :=
    push false (encS 0#12 reg 0#5 0b010#3) 0#32 false false false arr

  -- === Scenario A: Auto-Detect RISC-V 32-bit Mode ===
  inputs := push true (encS 0#12 1#5 0#5 0b010#3) 0#32 false false false inputs -- reset suppresses RV32I SW
  -- First instruction after reset: ADDI x1, x0, 15 (latches RISC-V mode)
  inputs := push false (encI 15#12 0#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 1#5 inputs
  -- I-type non-ADD operations (SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
  inputs := push false (encI 0x010#12 1#5 FUNCT3_SLT 2#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x0FF#12 1#5 FUNCT3_XOR 3#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x001#12 1#5 FUNCT3_SLL 4#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x0F0#12 1#5 FUNCT3_OR 10#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x007#12 1#5 FUNCT3_AND 11#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0xFFF#12 0#5 FUNCT3_ADD_SUB 12#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x12 = -1
  inputs := push false (encI 0x404#12 12#5 FUNCT3_SRL_SRA 13#5 OPCODE_I_TYPE) 0#32 false false false inputs -- SRAI -1 >> 4
  inputs := push false (encI 0x004#12 12#5 FUNCT3_SRL_SRA 14#5 OPCODE_I_TYPE) 0#32 false false false inputs -- SRLI -1 >>> 4
  for r in [2#5, 3#5, 4#5, 10#5, 11#5, 13#5, 14#5] do
    inputs := observeRv r inputs
  -- R-type (ADD, SUB), AUIPC, Loads (LB, LBU, LH, LHU, LW), Sub-word Stores (SB, SH, SW)
  inputs := push false (encR 0b0000000#7 3#5 1#5 FUNCT3_ADD_SUB 5#5) 0#32 false false false inputs
  inputs := observeRv 5#5 inputs
  inputs := push false (encR 0b0100000#7 1#5 3#5 FUNCT3_ADD_SUB 5#5) 0#32 false false false inputs -- SUB
  inputs := observeRv 5#5 inputs
  inputs := push false (encU 0x00002#20 15#5 OPCODE_AUIPC) 0#32 false false false inputs -- AUIPC
  inputs := observeRv 15#5 inputs
  for off in [0#12, 1#12, 2#12, 3#12] do
    for f3 in [0b000#3, 0b100#3, 0b001#3, 0b101#3, 0b010#3] do
      inputs := push false (encI off 0#5 f3 6#5 OPCODE_LOAD) 0x817F8081#32 false false false inputs
      inputs := observeRv 6#5 inputs
  for off in [0#12, 1#12, 2#12, 3#12] do
    inputs := push false (encS off 6#5 0#5 0b000#3) 0#32 false false false inputs -- SB
  for off in [0#12, 2#12] do
    inputs := push false (encS off 6#5 0#5 0b001#3) 0#32 false false false inputs -- SH
  -- Branches (BEQ, BNE, BLT, BGE, BLTU, BGEU), JAL, JALR (odd target LSB masking)
  for f3 in [FUNCT3_BEQ, FUNCT3_BNE, FUNCT3_BLT, FUNCT3_BGE, FUNCT3_BLTU, FUNCT3_BGEU] do
    inputs := push false (encB 0x0010#13 12#5 1#5 f3) 0#32 false false false inputs
    inputs := push false (encB 0x0010#13 1#5 1#5 f3) 0#32 false false false inputs
  inputs := push false (encJ 0x000040#21 16#5) 0#32 false false false inputs -- JAL
  inputs := observeRv 16#5 inputs
  inputs := push false (encI 0x005#12 0#5 0b000#3 17#5 OPCODE_JALR) 0#32 false false false inputs -- JALR odd target
  inputs := observeRv 17#5 inputs
  -- Zicsr + Masked Multi-IRQ Priority + IRQ Preemption (during SW and ADDI rd!=x0) + ECALL + EBREAK + MRET
  inputs := push false (encU 0x00001#20 7#5 OPCODE_LUI) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MTVEC 7#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) 0#32 false false false inputs
  -- Enable only MEIE (0x800) in mie, then assert both timerIrq and extIrq during SW and ADDI
  inputs := push false (encI 0x001#12 7#5 FUNCT3_SRL_SRA 9#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x9 = 0x800
  inputs := push false (encCsr CSR_MIE 9#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs
  inputs := push false (encS 0#12 1#5 0#5 0b010#3) 0#32 true true false inputs -- preempted SW, cause = MEI
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := push false (encI 0x123#12 0#5 FUNCT3_ADD_SUB 20#5 OPCODE_I_TYPE) 0#32 false true false inputs -- preempted ADDI x20
  inputs := observeRv 20#5 inputs -- x20 must remain 0
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- ECALL
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := push false (encCsr 0x001#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- EBREAK
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := observeRv 8#5 inputs
  -- Reserved RV32I/SYSTEM encodings in Unified mode (RE-02/RE-03): must execute strictly as NOPs
  inputs := push false (encR 0b0000001#7 3#5 1#5 FUNCT3_ADD_SUB 5#5) 0#32 false false false inputs -- MUL funct7=1
  inputs := observeRv 5#5 inputs
  inputs := push false (encCsr CSR_MISA 1#5 0b100#3 5#5) 0#32 false false false inputs -- SYSTEM funct3=100 reading misa
  inputs := observeRv 5#5 inputs
  inputs := push false (encI 0x401#12 1#5 FUNCT3_SLL 5#5 OPCODE_I_TYPE) 0#32 false false false inputs -- invalid SLLI
  inputs := observeRv 5#5 inputs
  inputs := push false (encI 0x021#12 1#5 FUNCT3_SRL_SRA 5#5 OPCODE_I_TYPE) 0#32 false false false inputs -- invalid SRLI
  inputs := observeRv 5#5 inputs
  for lf3 in [0b011#3, 0b110#3, 0b111#3] do
    inputs := push false (encI 0#12 0#5 lf3 5#5 OPCODE_LOAD) 0xDEADBEEF#32 false false false inputs
    inputs := observeRv 5#5 inputs
  inputs := push false (encI 0x010#12 0#5 0b001#3 5#5 OPCODE_JALR) 0#32 false false false inputs -- invalid JALR
  inputs := observeRv 5#5 inputs
  inputs := push false (encB 0x010#13 1#5 1#5 0b010#3) 0#32 false false false inputs -- invalid BRANCH
  -- Invalid PRIV (ECALL/EBREAK/MRET with non-zero rd or rs1 individually, and unknown PRIV imm=0x102) (RE2-01)
  inputs := push false (encCsr 0x000#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- ECALL rs1!=0
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- ECALL rd!=0
  inputs := push false (encCsr 0x001#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- EBREAK rs1!=0
  inputs := push false (encCsr 0x001#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- EBREAK rd!=0
  inputs := push false (encCsr 0x302#12 1#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET rs1!=0
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 1#5) 0#32 false false false inputs -- MRET rd!=0
  inputs := push false (encCsr 0x102#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- unknown PRIV imm

  -- === Scenario A2: Boot directly with OPCODE_SYSTEM (CSRRSI x0, mstatus, 8) ===
  inputs := push true 0#32 0#32 false false false inputs
  inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) 0#32 false false false inputs
  inputs := push false (encI 42#12 0#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 1#5 inputs

  -- === Scenario B: Auto-Detect Hack 16-bit Mode ===
  inputs := push true 0#32 0#32 false false false inputs
  let hInstr (w16 : BitVec 16) : BitVec 32 := w16.zeroExtend 32
  -- First instruction after reset: @16384 (`m2h` crt0 entry -> latches Hack mode)
  inputs := push false (hInstr (mkAInstr 16384#15)) 0#32 false false false inputs
  -- @10, D = A, @5, M = D + A (15), M = D - A (5)
  inputs := push false (hInstr (mkAInstr 10#15)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b110000#6 0b010#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkAInstr 5#15)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b000010#6 0b001#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b010011#6 0b001#3 0b000#3)) 0#32 false false false inputs
  -- All 18 standard Hack comps with a=0 and a=1, with non-zero upper 16-bit noise on dataIn (`0xDEAD0007`)
  -- and external IRQ lines asserted (verifying Hack mode immunity to IRQ lines)
  for c in standardComps do
    inputs := push false (hInstr (mkCInstr false c 0b001#3 0b000#3)) 0xDEAD0007#32 true true true inputs
    inputs := push false (hInstr (mkCInstr true  c 0b001#3 0b000#3)) 0xDEAD0007#32 true true true inputs
  -- Simultaneous destination writes: AD = D+1, AMD = D+1
  inputs := push false (hInstr (mkCInstr false 0b011111#6 0b110#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)) 0#32 false false false inputs -- observe D
  inputs := push false (hInstr (mkCInstr false 0b011111#6 0b111#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)) 0#32 false false false inputs -- observe D
  -- All 8 jump conditions (null, JGT, JEQ, JGE, JLT, JNE, JLE, JMP) x {neg (-1), zero (0), pos (+1)}
  -- with non-zero jump targets verifying byte-addressed PC = A << 1
  let signComps : List (BitVec 6) := [0b111010#6, 0b101010#6, 0b111111#6] -- -1, 0, +1
  for jNat in [:8] do
    let j := BitVec.ofNat 3 jNat
    for c in signComps do
      inputs := push false (hInstr (mkAInstr (BitVec.ofNat 15 (5 + jNat * 2)))) 0#32 false false false inputs
      inputs := push false (hInstr (mkCInstr false c 0b000#3 j)) 0#32 false false false inputs
  -- Explicit @16; 0;JMP and @5; 0;JMP -> PC must become 32 (0x20) and 10 (0x0A)
  inputs := push false (hInstr (mkAInstr 16#15)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b101010#6 0b000#3 0b111#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkAInstr 5#15)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b101010#6 0b000#3 0b111#3)) 0#32 false false false inputs
  -- A[15]=1 jump (A = -1 via A=-1, then 0;JMP -> PC = 0x1FFFE) and reserved comp fallback (c=000001)
  inputs := push false (hInstr (mkCInstr false 0b111010#6 0b100#3 0b000#3)) 0#32 false false false inputs -- A=-1
  inputs := push false (hInstr (mkCInstr false 0b101010#6 0b000#3 0b111#3)) 0#32 false false false inputs -- 0;JMP (A[15]=1)
  inputs := push false (hInstr (mkCInstr false 0b000001#6 0b001#3 0b000#3)) 0#32 false false false inputs -- reserved comp M=fallback
  -- Reset asserted during Hack M=D write (verifies memWrite/memWstrb suppression in Hack mode)
  inputs := push true (hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkAInstr 1#15)) 0#32 false false false inputs

  -- === Scenario C: Reset from Hack back to RV32I (verifying state erasure & zero leakage) ===
  inputs := push true 0#32 0#32 false false false inputs
  inputs := push false (encI 0#12 1#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 1#5 inputs
  inputs := observeRv 2#5 inputs

  -- === Scenario D: Seeded Dual-Mode Randomized Stress Trace (10,000 cycles) ===
  -- Alternates between RV32I and Hack sessions across periodic resets, exercising all RV32I
  -- instruction families (R/I/LOAD/STORE/BRANCH/LUI/AUIPC/JAL/JALR/FENCE/CSR/PRIV), periodic
  -- MIE/mie re-enable for RE-01 interrupt preemption, ~1/13 reserved-encoding fuzzing (RE-03),
  -- reset-during-store suppression, and full 16-bit Hack space (including reserved comps & A[15]=1).
  let csrAddrs : List (BitVec 12) :=
    [CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH, CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP]
  let validOpcodes : List (BitVec 7) :=
    [OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_STORE, OPCODE_BRANCH,
     OPCODE_JAL, OPCODE_JALR, OPCODE_LUI, OPCODE_AUIPC, OPCODE_SYSTEM, 0b0001111#7]
  let mut g := Prng.init 0x0F1F1ED1
  let mut inHackSession : Bool := false
  for idx in [:10000] do
    let sessionStep := idx % 500
    let (dataIn, g1) := g.nextBv32
    let (r1n, g2) := g1.nextNat 32
    let (r2n, g3) := g2.nextNat 32
    let (rdn, g4) := g3.nextNat 32
    let (immW, g5) := g4.nextBv32
    let (opKind, g6) := g5.nextNat 13
    let (f3n, g7) := g6.nextNat 8
    let (irqBits, g8) := g7.nextNat 12
    g := g8
    let tIrq := (irqBits == 1) || (irqBits == 4)
    let eIrq := (irqBits == 2) || (irqBits == 4)
    let sIrq := (irqBits == 3) || (irqBits == 4)
    if sessionStep == 0 then
      inHackSession := ((idx / 500) % 2 == 1)
      let rstInstr :=
        if inHackSession then hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)
        else encS 0#12 1#5 0#5 0b010#3
      inputs := push true rstInstr dataIn tIrq eIrq sIrq inputs
    else if sessionStep == 1 then
      let bootInstr :=
        if inHackSession then hInstr (mkAInstr 16384#15)
        else encI 1#12 0#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE
      inputs := push false bootInstr dataIn false false false inputs
    else if inHackSession then
      let (w16, g9) := g.nextBv16
      g := g9
      inputs := push false (hInstr w16) dataIn tIrq eIrq sIrq inputs
    else
      let sub64 := sessionStep % 64
      let sub16 := sessionStep % 16
      if sub64 == 2 then
        inputs := push false (encU 0x00001#20 9#5 OPCODE_LUI) dataIn false false false inputs
      else if sub64 == 3 then
        inputs := push false (encCsr CSR_MTVEC 9#5 FUNCT3_CSRRW 0#5) dataIn false false false inputs
      else if sub64 == 4 then
        inputs := push false (encI 0x888#12 9#5 FUNCT3_ADD_SUB 9#5 OPCODE_I_TYPE) dataIn false false false inputs
      else if sub64 == 5 then
        inputs := push false (encCsr CSR_MIE 9#5 FUNCT3_CSRRS 0#5) dataIn false false false inputs
      else if sub16 == 6 then
        inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) dataIn false false false inputs
      else
        let r1 := BitVec.ofNat 5 r1n
        let r2 := BitVec.ofNat 5 r2n
        let rd := BitVec.ofNat 5 rdn
        let f3 := BitVec.ofNat 3 f3n
        let inst : BitVec 32 :=
          match opKind with
          | 0 => -- I-type ALU (with SRAI/SRLI bit 30 varied)
            let imm12 := if f3 == FUNCT3_SRL_SRA && (immW.toNat % 2 == 1)
                         then (immW.truncate 12) ||| 0x400#12
                         else (immW.truncate 12) &&& 0xBFF#12
            encI imm12 r1 f3 rd OPCODE_I_TYPE
          | 1 => -- R-type ALU
            let f7 : BitVec 7 := if immW.toNat % 2 == 1 then 0b0100000#7 else 0#7
            encR f7 r2 r1 f3 rd
          | 2 => -- Load (LB, LH, LW, LBU, LHU)
            let lf3 := match f3n % 5 with
                       | 0 => 0b000#3 | 1 => 0b001#3 | 2 => 0b010#3 | 3 => 0b100#3 | _ => 0b101#3
            encI (immW.truncate 12) r1 lf3 rd OPCODE_LOAD
          | 3 => -- Store (SB, SH, SW)
            let sf3 := BitVec.ofNat 3 (f3n % 3)
            encS (immW.truncate 12) r2 r1 sf3
          | 4 => -- Branch (BEQ, BNE, BLT, BGE, BLTU, BGEU)
            let bf3 := match f3n % 6 with
                       | 0 => FUNCT3_BEQ | 1 => FUNCT3_BNE | 2 => FUNCT3_BLT
                       | 3 => FUNCT3_BGE | 4 => FUNCT3_BLTU | _ => FUNCT3_BGEU
            encB ((immW.truncate 13) &&& 0x1FFE#13) r2 r1 bf3
          | 5 => encU (immW.truncate 20) rd OPCODE_LUI
          | 6 => encU (immW.truncate 20) rd OPCODE_AUIPC
          | 7 => encJ ((immW.truncate 21) &&& 0x1FFFFE#21) rd
          | 8 => encI (immW.truncate 12) r1 0b000#3 rd OPCODE_JALR
          | 9 => -- Zicsr
            let cAddr := csrAddrs.getD (immW.toNat % csrAddrs.length) CSR_MSCRATCH
            let cf3 := match f3n % 6 with
                       | 0 => FUNCT3_CSRRW | 1 => FUNCT3_CSRRS | 2 => FUNCT3_CSRRC
                       | 3 => FUNCT3_CSRRWI | 4 => FUNCT3_CSRRSI | _ => FUNCT3_CSRRCI
            encCsr cAddr r1 cf3 rd
          | 10 => -- PRIV (ECALL / EBREAK / MRET)
            let pImm := match f3n % 3 with
                        | 0 => 0x000#12 | 1 => 0x001#12 | _ => 0x302#12
            encCsr pImm 0#5 FUNCT3_PRIV 0#5
          | 11 => encFence
          | _ => -- Valid opcode + random upper 25 bits (RE-03 reserved-encoding fuzzing)
            let op := validOpcodes.getD (r1n % validOpcodes.length) OPCODE_R_TYPE
            (immW.extractLsb' 7 25) ++ op
        inputs := push false inst dataIn tIrq eIrq sIrq inputs

  let mut st : UnifiedState := {}
  let mut lines : Array String := #[]
  for inp in inputs do
    let out := evalComb st inp
    lines := lines.push
      s!"{boolToBit inp.reset} {boolToBit inp.timerIrq} {boolToBit inp.extIrq} {boolToBit inp.swIrq} {bvToHex inp.instr} {bvToHex inp.dataIn} {boolToBit out.activeMode} {bvToHex out.pcOut} {bvToHex out.dataAddr} {bvToHex out.dataOut} {boolToBit out.memWrite} {bvToBin out.memWstrb}"
    st := step st inp
  return lines.toList

end HackCpuFormal.Unified
