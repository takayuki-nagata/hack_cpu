import HackCpuFormal.Common.Prng
import HackCpuFormal.Hack.Vectors
import HackCpuFormal.Rv32i.Vectors
import HackCpuFormal.Unified.Cpu

namespace HackCpuFormal.Unified

open HackCpuFormal.Common
open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

/-- Generate cycle-accurate golden trace for `rtl/unified/unified_cpu.vhd`.
    Covers: (A) RV32I auto-detect + RV32I/Zicsr execution, and (B) Hack auto-detect + Hack 16-bit execution.
    Format: `<rst> <tIrq> <eIrq> <sIrq> <instr_hex8> <dataIn_hex8> <expMode> <expPc_hex8> <expAddr_hex8> <expDataOut_hex8> <expMemW>` -/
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
  -- R-type, Load, Branch, JAL, JALR
  inputs := push false (encR 0b0000000#7 3#5 1#5 FUNCT3_ADD_SUB 5#5) 0#32 false false false inputs
  inputs := observeRv 5#5 inputs
  inputs := push false (encI 0x001#12 0#5 0b000#3 6#5 OPCODE_LOAD) 0x817F8001#32 false false false inputs
  inputs := observeRv 6#5 inputs
  -- Zicsr + ECALL + MRET
  inputs := push false (encU 0x00001#20 7#5 OPCODE_LUI) 0#32 false false false inputs
  inputs := push false (encCsr CSR_MTVEC 7#5 FUNCT3_CSRRW 0#5) 0#32 false false false inputs
  inputs := push false (encCsr 0x000#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- ECALL
  inputs := push false (encCsr CSR_MCAUSE 0#5 FUNCT3_CSRRS 8#5) 0#32 false false false inputs
  inputs := observeRv 8#5 inputs
  inputs := push false (encCsr 0x302#12 0#5 FUNCT3_PRIV 0#5) 0#32 false false false inputs -- MRET
  inputs := observeRv 8#5 inputs

  -- === Scenario B: Auto-Detect Hack 16-bit Mode ===
  inputs := push true 0#32 0#32 false false false inputs
  let hInstr (w16 : BitVec 16) : BitVec 32 := w16.zeroExtend 32
  -- First instruction after reset: @10 (Hack A-instruction -> latches Hack mode)
  inputs := push false (hInstr (mkAInstr 10#15)) 0#32 false false false inputs
  -- D = A
  inputs := push false (hInstr (mkCInstr false 0b110000#6 0b010#3 0b000#3)) 0#32 false false false inputs
  -- @5
  inputs := push false (hInstr (mkAInstr 5#15)) 0#32 false false false inputs
  -- M = D + A (10 + 5 = 15)
  inputs := push false (hInstr (mkCInstr false 0b000010#6 0b001#3 0b000#3)) 0#32 false false false inputs
  -- M = D - A (10 - 5 = 5)
  inputs := push false (hInstr (mkCInstr false 0b010011#6 0b001#3 0b000#3)) 0#32 false false false inputs
  -- All 18 standard Hack comps with a=0 and a=1 (output to M)
  for c in standardComps do
    inputs := push false (hInstr (mkCInstr false c 0b001#3 0b000#3)) 0x00000007#32 false false false inputs
    inputs := push false (hInstr (mkCInstr true  c 0b001#3 0b000#3)) 0x00000007#32 false false false inputs
  -- Simultaneous destination writes: AD = D+1, AMD = D+1
  inputs := push false (hInstr (mkCInstr false 0b011111#6 0b110#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)) 0#32 false false false inputs -- observe D
  inputs := push false (hInstr (mkCInstr false 0b011111#6 0b111#3 0b000#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b001100#6 0b001#3 0b000#3)) 0#32 false false false inputs -- observe D
  -- Jump test: @0x20, 0;JMP
  inputs := push false (hInstr (mkAInstr 0x0020#15)) 0#32 false false false inputs
  inputs := push false (hInstr (mkCInstr false 0b101010#6 0b000#3 0b111#3)) 0#32 false false false inputs
  inputs := push false (hInstr (mkAInstr 0x0001#15)) 0#32 false false false inputs

  let mut st : UnifiedState := {}
  let mut lines : Array String := #[]
  for inp in inputs do
    let out := evalComb st inp
    lines := lines.push
      s!"{boolToBit inp.reset} {boolToBit inp.timerIrq} {boolToBit inp.extIrq} {boolToBit inp.swIrq} {bvToHex inp.instr} {bvToHex inp.dataIn} {boolToBit out.activeMode} {bvToHex out.pcOut} {bvToHex out.dataAddr} {bvToHex out.dataOut} {boolToBit out.memWrite}"
    st := step st inp
  return lines.toList

end HackCpuFormal.Unified
