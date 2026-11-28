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
  inputs := push true 0#32 0#32 false false false inputs
  -- First instruction after reset: ADDI x1, x0, 15 (latches RISC-V mode)
  inputs := push false (encI 15#12 0#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 1#5 inputs
  -- I-type non-ADD operations (SLTI, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
  inputs := push false (encI 0x010#12 1#5 FUNCT3_SLT 2#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x0FF#12 1#5 FUNCT3_XOR 3#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := push false (encI 0x001#12 1#5 FUNCT3_SLL 4#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 2#5 inputs
  inputs := observeRv 3#5 inputs
  inputs := observeRv 4#5 inputs
  -- R-type, Load, Sub-word Stores (SB, SH, SW across offsets), Branch, JAL, JALR
  inputs := push false (encR 0b0000000#7 3#5 1#5 FUNCT3_ADD_SUB 5#5) 0#32 false false false inputs
  inputs := observeRv 5#5 inputs
  inputs := push false (encI 0x001#12 0#5 0b000#3 6#5 OPCODE_LOAD) 0x817F8001#32 false false false inputs
  inputs := observeRv 6#5 inputs
  for off in [0#12, 1#12, 2#12, 3#12] do
    inputs := push false (encS off 6#5 0#5 0b000#3) 0#32 false false false inputs -- SB
  for off in [0#12, 2#12] do
    inputs := push false (encS off 6#5 0#5 0b001#3) 0#32 false false false inputs -- SH
  -- Zicsr + Masked Multi-IRQ Priority + IRQ Preemption + ECALL + MRET
  inputs := push false (encU 0x00001#20 7#5 OPCODE_LUI) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MTVEC 7#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MSTATUS 0x08#5 FUNCT3_CSRRSI 0#5) 0#32 false false false inputs
  -- Enable only MEIE (0x800) in mie, then assert both timerIrq and extIrq during SW
  inputs := push false (encI 0x001#12 7#5 FUNCT3_SRL_SRA 9#5 OPCODE_I_TYPE) 0#32 false false false inputs -- x9 = 0x800
  inputs := push false (encCsr CSR_MIE 9#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs
  inputs := push false (encS 0#12 1#5 0#5 0b010#3) 0#32 true true false inputs -- preempted SW, cause = MEI
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- ECALL
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := observeRv 8#5 inputs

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
  inputs := push false (hInstr (mkAInstr 1#15)) 0#32 false false false inputs

  -- === Scenario C: Reset from Hack back to RV32I (verifying state erasure & zero leakage) ===
  inputs := push true 0#32 0#32 false false false inputs
  inputs := push false (encI 0#12 1#5 FUNCT3_ADD_SUB 1#5 OPCODE_I_TYPE) 0#32 false false false inputs
  inputs := observeRv 1#5 inputs
  inputs := observeRv 2#5 inputs

  let mut st : UnifiedState := {}
  let mut lines : Array String := #[]
  for inp in inputs do
    let out := evalComb st inp
    lines := lines.push
      s!"{boolToBit inp.reset} {boolToBit inp.timerIrq} {boolToBit inp.extIrq} {boolToBit inp.swIrq} {bvToHex inp.instr} {bvToHex inp.dataIn} {boolToBit out.activeMode} {bvToHex out.pcOut} {bvToHex out.dataAddr} {bvToHex out.dataOut} {boolToBit out.memWrite} {bvToBin out.memWstrb}"
    st := step st inp
  return lines.toList

end HackCpuFormal.Unified
