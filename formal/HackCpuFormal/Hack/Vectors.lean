import HackCpuFormal.Common.Prng
import HackCpuFormal.Hack.Types
import HackCpuFormal.Hack.Decode
import HackCpuFormal.Hack.Alu
import HackCpuFormal.Hack.Cpu

namespace HackCpuFormal.Hack

open HackCpuFormal.Common

/-- Standard 18 Nand2Tetris Hack `comp` codes (6 bits). -/
def standardComps : List (BitVec 6) :=
  [ 0b101010#6, 0b111111#6, 0b111010#6, 0b001100#6, 0b110000#6,
    0b001101#6, 0b110001#6, 0b001111#6, 0b110011#6, 0b011111#6,
    0b110111#6, 0b001110#6, 0b110010#6, 0b000010#6, 0b010011#6,
    0b000111#6, 0b000000#6, 0b010101#6 ]

def mkAInstr (v : BitVec 15) : BitVec 16 := 0#1 ++ v

def mkCInstr (a : Bool) (c : BitVec 6) (d : BitVec 3) (j : BitVec 3) : BitVec 16 :=
  let aBv : BitVec 1 := if a then 1#1 else 0#1
  0b111#3 ++ aBv ++ c ++ d ++ j

/-- Generate golden vectors for `rtl/hack/alu.vhd`.
    Format: `<X_hex4> <Y_hex4> <c_bin6> <expO_hex4> <expZr> <expNg>` -/
def genAluVectors : List String := Id.run do
  let mut lines : Array String := #[]
  let bVals := [0x0000#16, 0x0001#16, 0x7FFF#16, 0x8000#16, 0xFFFF#16, 0x5555#16, 0xAAAA#16]
  -- 1. All 64 control codes x boundary pairs
  for cNat in [:64] do
    let c := BitVec.ofNat 6 cNat
    let ctrl := AluCtrl.ofBitVec c
    for x in bVals do
      for y in bVals do
        let r := alu x y ctrl
        lines := lines.push s!"{bvToHex x} {bvToHex y} {bvToBin c} {bvToHex r.out} {boolToBit r.zr} {boolToBit r.ng}"
  -- 2. Random stress vectors
  let mut g := Prng.init 0xA1016001
  for _ in [:512] do
    let (x, g1) := g.nextBv16
    let (y, g2) := g1.nextBv16
    let (cNat, g3) := g2.nextNat 64
    g := g3
    let c := BitVec.ofNat 6 cNat
    let r := alu x y (AluCtrl.ofBitVec c)
    lines := lines.push s!"{bvToHex x} {bvToHex y} {bvToBin c} {bvToHex r.out} {boolToBit r.zr} {boolToBit r.ng}"
  return lines.toList

/-- Generate golden vectors for `rtl/hack/decode.vhd`.
    Format: `<inst_hex4> <expI> <expV_bin15> <expA> <expC_bin6> <expD_bin3> <expJ_bin3>` -/
def genDecodeVectors : List String := Id.run do
  let mut insts : Array (BitVec 16) := #[]
  -- Boundary & single-bit patterns (including 100..., 101..., 110..., 111...)
  for v in boundary16 do
    insts := insts.push v
  for bit in [:16] do
    insts := insts.push (1#16 <<< bit)
    insts := insts.push (~~~(1#16 <<< bit))
  -- All 18 standard C-instructions with varied dest/jump
  for c in standardComps do
    for a in [false, true] do
      for dNat in [:8] do
        let jNat := dNat
        insts := insts.push (mkCInstr a c (BitVec.ofNat 3 dNat) (BitVec.ofNat 3 jNat))
  -- Random instructions
  let mut g := Prng.init 0xDEC0DE16
  for _ in [:512] do
    let (w, g') := g.nextBv16
    g := g'
    insts := insts.push w
  let mut lines : Array String := #[]
  for inst in insts do
    let r := decode inst
    lines := lines.push
      s!"{bvToHex inst} {boolToBit r.i} {bvToBin r.v} {boolToBit r.a} {bvToBin r.c} {bvToBin r.d} {bvToBin r.j}"
  return lines.toList

/-- Generate cycle-accurate golden trace for `rtl/hack/cpu.vhd`.
    Format: `<reset> <inst_hex4> <inM_hex4> <expOutM_hex4> <expWriteM> <expAddrM_bin15> <expPc_bin15>` -/
def genCpuTrace : List String := Id.run do
  let mut inputs : Array HackInput := #[]
  let pushInp (r : Bool) (inst : BitVec 16) (inM : BitVec 16) (arr : Array HackInput) :=
    arr.push { reset := r, instruction := inst, inM := inM }

  -- 1. Initial reset cycles
  inputs := pushInp true 0x0000#16 0x0000#16 inputs
  inputs := pushInp true 0xFFFF#16 0x1234#16 inputs

  -- 2. Boundary A-instructions (0x0000, 0x0001, 0x7FFF)
  for v in [0x0000#15, 0x0001#15, 0x7FFF#15, 0x5555#15, 0x2AAA#15] do
    inputs := pushInp false (mkAInstr v) 0xFFFF#16 inputs

  -- 3. Exhaustive 18 standard comps x a in {0,1} x boundary D/A/inM values
  let seedVals : List (BitVec 15) := [0x0000#15, 0x0001#15, 0x7FFF#15, 0x4000#15]
  let memVals  : List (BitVec 16) := [0x0000#16, 0x0001#16, 0x7FFF#16, 0x8000#16, 0xFFFF#16]
  for aVal in seedVals do
    -- Load A = aVal, D = A (or -A on alternating iterations)
    inputs := pushInp false (mkAInstr aVal) 0x0000#16 inputs
    inputs := pushInp false (mkCInstr false 0b110000#6 0b010#3 0b000#3) 0x0000#16 inputs -- D=A
    for c in standardComps do
      for aBit in [false, true] do
        for mVal in memVals do
          -- Write to M only (keep A, D stable during sweep)
          inputs := pushInp false (mkCInstr aBit c 0b001#3 0b000#3) mVal inputs

  -- 4. All 8 dest combinations (including AD, AM, MD, AMD)
  inputs := pushInp false (mkAInstr 0x1234#15) 0x8000#16 inputs
  inputs := pushInp false (mkCInstr true 0b110000#6 0b010#3 0b000#3) 0x8000#16 inputs -- D=M (0x8000)
  for dNat in [:8] do
    let d := BitVec.ofNat 3 dNat
    inputs := pushInp false (mkCInstr false 0b011111#6 d 0b000#3) 0xCAFE#16 inputs -- dest = D+1
    inputs := pushInp false (mkCInstr true  0b000010#6 d 0b000#3) 0x0001#16 inputs -- dest = D+M

  -- 5. All 8 jump conditions x {negative, zero, positive} outputs
  let signComps : List (BitVec 6) := [0b111010#6, 0b101010#6, 0b111111#6] -- -1, 0, +1
  for jNat in [:8] do
    let j := BitVec.ofNat 3 jNat
    for c in signComps do
      inputs := pushInp false (mkAInstr (BitVec.ofNat 15 (0x0100 + jNat * 16))) 0x0000#16 inputs
      inputs := pushInp false (mkCInstr false c 0b000#3 j) 0x0000#16 inputs

  -- 6. PC wrap-around boundary: jump to 0x7FFF then step
  inputs := pushInp false (mkAInstr 0x7FFF#15) 0x0000#16 inputs
  inputs := pushInp false (mkCInstr false 0b101010#6 0b000#3 0b111#3) 0x0000#16 inputs -- 0;JMP -> PC=0x7FFF
  inputs := pushInp false (mkAInstr 0x0005#15) 0x0000#16 inputs -- PC wraps 0x7FFF -> 0x8000 (pc[14:0]=0)
  inputs := pushInp false (mkAInstr 0x0006#15) 0x0000#16 inputs

  -- 7. Mid-stream reset invariance check (A and D preserved, PC -> 0)
  inputs := pushInp true 0xFFFF#16 0xAAAA#16 inputs
  inputs := pushInp false (mkCInstr false 0b001100#6 0b001#3 0b000#3) 0x0000#16 inputs -- M=D (observe D)
  inputs := pushInp false (mkCInstr false 0b110000#6 0b001#3 0b000#3) 0x0000#16 inputs -- M=A (observe A)

  -- 8. Seeded random stress sequence (1000 cycles)
  let mut g := Prng.init 0xC001C901
  for idx in [:1000] do
    let (inst, g1) := g.nextBv16
    let (inM, g2) := g1.nextBv16
    g := g2
    let rst := (idx % 250 == 125)
    inputs := pushInp rst inst inM inputs

  -- Run golden Hack model to emit (input, expected combinational output) per cycle
  let mut st : HackState := {}
  let mut lines : Array String := #[]
  for inp in inputs do
    let out := evalComb st inp
    lines := lines.push
      s!"{boolToBit inp.reset} {bvToHex inp.instruction} {bvToHex inp.inM} {bvToHex out.outM} {boolToBit out.writeM} {bvToBin out.addressM} {bvToBin out.pc}"
    st := step st inp
  return lines.toList

end HackCpuFormal.Hack
