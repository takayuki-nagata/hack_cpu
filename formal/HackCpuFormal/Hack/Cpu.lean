import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Alu
import HackCpuFormal.Hack.Decode

namespace HackCpuFormal.Hack

/-! ### Standalone 16-Bit Hack CPU State & I/O Types (`rtl/hack/cpu.vhd`) -/

/-- Architectural state of the standalone 16-bit Hack CPU (`rtl/hack/cpu.vhd`). -/
structure HackState where
  aReg  : BitVec 16 := 0#16
  dReg  : BitVec 16 := 0#16
  pcReg : BitVec 16 := 0#16
  deriving Repr, BEq, DecidableEq

abbrev State := HackState

/-- Cycle inputs to `rtl/hack/cpu.vhd`. -/
structure HackInput where
  inM         : BitVec 16
  instruction : BitVec 16
  reset       : Bool
  deriving Repr, BEq, DecidableEq

abbrev Input := HackInput

/-- Cycle combinational outputs of `rtl/hack/cpu.vhd`. -/
structure HackOutput where
  outM     : BitVec 16
  writeM   : Bool
  addressM : BitVec 15
  pc       : BitVec 15
  deriving Repr, BEq, DecidableEq

abbrev Output := HackOutput

/-! ### Cycle-Accurate Operational Semantics -/

/-- Evaluate Hack jump condition from `j` (MSB=j1=<0, mid=j2==0, LSB=j3=>0) and ALU flags. -/
def shouldJump (j : BitVec 3) (zr ng : Bool) : Bool :=
  (j.getLsbD 2 && ng) ||
  (j.getLsbD 1 && zr) ||
  (j.getLsbD 0 && !ng && !zr)

/-- Evaluate algebraic `JumpCond` on a 16-bit ALU output value `v`. -/
def JumpCond.eval (jc : JumpCond) (v : BitVec 16) : Bool :=
  shouldJump jc.toBits (v == 0#16) v.msb

/-- Combinational outputs of the Hack CPU (`rtl/hack/cpu.vhd`). -/
def evalComb (s : HackState) (inp : HackInput) : HackOutput :=
  let dec := decode inp.instruction
  let yIn := if dec.a then inp.inM else s.aReg
  let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
  { outM     := aluRes.out
    writeM   := dec.d.getLsbD 0
    addressM := s.aReg.truncate 15
    pc       := s.pcReg.truncate 15 }

/-- Synchronous next-state transition of the Hack CPU on rising clock edge. -/
def step (s : HackState) (inp : HackInput) : HackState :=
  if inp.reset then
    { s with pcReg := 0#16 }
  else
    let dec := decode inp.instruction
    let yIn := if dec.a then inp.inM else s.aReg
    let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
    let aNext :=
      if !dec.i then
        0#1 ++ dec.v
      else if dec.d.getLsbD 2 then
        aluRes.out
      else
        s.aReg
    let dNext :=
      if dec.d.getLsbD 1 then
        aluRes.out
      else
        s.dReg
    let pcNext :=
      if shouldJump dec.j aluRes.zr aluRes.ng then
        s.aReg
      else
        s.pcReg + 1#16
    { aReg := aNext, dReg := dNext, pcReg := pcNext }

/-! ### Pin-Level Architectural Invariants & Theorems -/

/-- Reset clears `pcReg` to 0 while preserving `aReg` and `dReg`. -/
theorem step_reset_spec (s : HackState) (inp : HackInput) (h : inp.reset = true) :
    step s inp = { s with pcReg := 0#16 } := by
  simp [step, h]

/-- `addressM` and `pc` always expose the lower 15 bits of `aReg` and `pcReg`. -/
theorem evalComb_addr_pc_spec (s : HackState) (inp : HackInput) :
    (evalComb s inp).addressM = s.aReg.truncate 15 ∧
    (evalComb s inp).pc = s.pcReg.truncate 15 := by
  simp [evalComb]

/-- Executing an A-instruction loads `0 ++ v` into `A`, preserves `D`,
    deasserts `writeM`, and increments `PC` by 1. -/
theorem step_a_instr_spec (s : HackState) (inp : HackInput)
    (hres : inp.reset = false) (ha : inp.instruction.msb = false) :
    (step s inp).aReg = inp.instruction ∧
    (step s inp).aReg.msb = false ∧
    (step s inp).dReg = s.dReg ∧
    (step s inp).pcReg = s.pcReg + 1#16 ∧
    (evalComb s inp).writeM = false := by
  have hrt : (0#1 ++ inp.instruction.truncate 15) = inp.instruction := by bv_decide
  simp [step, evalComb, decode, shouldJump, hres, ha, hrt]

/-! ### Complete 8-way Jump Condition Equivalence with Signed 16-bit Arithmetic -/

theorem jump_null (v : BitVec 16) :
    shouldJump 0b000#3 (v == 0#16) v.msb = false := by
  simp only [shouldJump]; bv_decide

theorem jump_jgt (v : BitVec 16) :
    shouldJump 0b001#3 (v == 0#16) v.msb = BitVec.slt 0#16 v := by
  simp only [shouldJump]; bv_decide

theorem jump_jeq (v : BitVec 16) :
    shouldJump 0b010#3 (v == 0#16) v.msb = (v == 0#16) := by
  simp only [shouldJump]; bv_decide

theorem jump_jge (v : BitVec 16) :
    shouldJump 0b011#3 (v == 0#16) v.msb = BitVec.sle 0#16 v := by
  simp only [shouldJump]; bv_decide

theorem jump_jlt (v : BitVec 16) :
    shouldJump 0b100#3 (v == 0#16) v.msb = BitVec.slt v 0#16 := by
  simp only [shouldJump]; bv_decide

theorem jump_jne (v : BitVec 16) :
    shouldJump 0b101#3 (v == 0#16) v.msb = (v != 0#16) := by
  simp only [shouldJump]; bv_decide

theorem jump_jle (v : BitVec 16) :
    shouldJump 0b110#3 (v == 0#16) v.msb = BitVec.sle v 0#16 := by
  simp only [shouldJump]; bv_decide

theorem jump_jmp (v : BitVec 16) :
    shouldJump 0b111#3 (v == 0#16) v.msb = true := by
  simp only [shouldJump]; bv_decide

/-- Complete combinational output characterization for any C-instruction. -/
theorem evalComb_c_instr_spec (s : HackState) (inp : HackInput) (hc : inp.instruction.msb = true) :
    let dec := decode inp.instruction
    let yIn := if dec.a then inp.inM else s.aReg
    let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
    evalComb s inp =
      { outM     := aluRes.out
        writeM   := dec.d.getLsbD 0
        addressM := s.aReg.truncate 15
        pc       := s.pcReg.truncate 15 } := by
  simp [evalComb, decode, hc]

/-- C-instruction destination bits `d1/d2/d3` independently control `A`, `D`, and `writeM`
    (including simultaneous writes such as `AD=...` and `AMD=...`). -/
theorem step_c_dest_spec (s : HackState) (inp : HackInput)
    (hres : inp.reset = false) (hc : inp.instruction.msb = true) :
    let out := (evalComb s inp).outM
    let dec := decode inp.instruction
    (step s inp).aReg = (if dec.d.getLsbD 2 then out else s.aReg) ∧
    (step s inp).dReg = (if dec.d.getLsbD 1 then out else s.dReg) ∧
    (evalComb s inp).writeM = dec.d.getLsbD 0 := by
  simp [step, evalComb, decode, hres, hc]

/-- C-instruction PC transition: jumps to the *previous* `s.aReg` (even if `A` is written in the
    same cycle, e.g. `A=D;JMP`) when `shouldJump` holds, and increments by 1 otherwise. -/
theorem step_c_pc_spec (s : HackState) (inp : HackInput)
    (hres : inp.reset = false) (hc : inp.instruction.msb = true) :
    let dec := decode inp.instruction
    let yIn := if dec.a then inp.inM else s.aReg
    let aluRes := alu s.dReg yIn (AluCtrl.ofBitVec dec.c)
    (step s inp).pcReg =
      (if shouldJump dec.j aluRes.zr aluRes.ng then s.aReg else s.pcReg + 1#16) := by
  simp [step, decode, hres, hc]

/-- Complete algebraic step specification for an encoded `Instr.a v`. -/
theorem step_encode_a (s : HackState) (v : BitVec 15) (inM : BitVec 16) :
    let inp : HackInput := { inM := inM, instruction := (Instr.a v).encode, reset := false }
    step s inp = { aReg := 0#1 ++ v, dReg := s.dReg, pcReg := s.pcReg + 1#16 } ∧
    (evalComb s inp).writeM = false := by
  simp [Instr.encode, step, evalComb, decode_mkAInstr, shouldJump]

/-- Complete algebraic step & output specification for an encoded `Instr.c useM comp dest jump`. -/
theorem step_encode_c (s : HackState) (useM : Bool) (comp : Comp)
    (dest : DestMask) (jump : JumpCond) (inM : BitVec 16) :
    let inp : HackInput :=
      { inM := inM, instruction := (Instr.c useM comp dest jump).encode, reset := false }
    let yIn := if useM then inM else s.aReg
    let val := comp.eval s.dReg yIn
    (evalComb s inp).outM = val ∧
    (evalComb s inp).writeM = dest.m ∧
    (evalComb s inp).addressM = s.aReg.truncate 15 ∧
    (evalComb s inp).pc = s.pcReg.truncate 15 ∧
    step s inp =
      { aReg  := if dest.a then val else s.aReg
        dReg  := if dest.d then val else s.dReg
        pcReg := if jump.eval val then s.aReg else s.pcReg + 1#16 } := by
  have hd2 : dest.toBits.getLsbD 2 = dest.a := by cases dest with | mk a d m => cases a <;> cases d <;> cases m <;> decide
  have hd1 : dest.toBits.getLsbD 1 = dest.d := by cases dest with | mk a d m => cases a <;> cases d <;> cases m <;> decide
  have hd0 : dest.toBits.getLsbD 0 = dest.m := by cases dest with | mk a d m => cases a <;> cases d <;> cases m <;> decide
  have halu := alu_comp_correct comp s.dReg (if useM then inM else s.aReg)
  have hzr : (alu s.dReg (if useM then inM else s.aReg) (AluCtrl.ofBitVec comp.toBits)).zr =
      (comp.eval s.dReg (if useM then inM else s.aReg) == 0#16) := by
    simp [alu, ← halu]
  have hng : (alu s.dReg (if useM then inM else s.aReg) (AluCtrl.ofBitVec comp.toBits)).ng =
      (comp.eval s.dReg (if useM then inM else s.aReg)).msb := by
    simp [alu, ← halu]
  simp only [Instr.encode, evalComb, step, decode_mkCInstr, AluCtrl.ofBitVec,
             hd2, hd1, hd0, halu, hzr, hng, JumpCond.eval]
  exact ⟨trivial, trivial, trivial, trivial, rfl⟩

/-! ### Closed Architectural Machine Semantics (CPU + ROM + 32K×16-Bit RAM) -/

/-- Instruction ROM image (up to 32K 16-bit words). -/
abbrev Rom := List (BitVec 16)

/-- Functional 32K×16-bit Data RAM (`addressM : BitVec 15 → BitVec 16`). -/
abbrev Ram := BitVec 15 → BitVec 16

/-- Closed Hack machine state combining CPU registers with Data RAM. -/
structure Machine where
  cpu : HackState := {}
  ram : Ram := fun _ => 0#16

/-- Update a single 15-bit RAM address in a functional memory map. -/
def updateRam (ram : Ram) (addr : BitVec 15) (val : BitVec 16) : Ram :=
  fun a => if a == addr then val else ram a

/-- Read the ROM instruction at `pc`, defaulting to `0#16` (`@0`) if out of bounds.
    Note (F-08): The standalone hardware `pc` pin is 15-bit (`pcReg.truncate 15`, addressing
    32K words `0x0000..0x7FFF`). Whole-machine equivalence between `Hack.Machine` and physical
    32K ROM hardware therefore assumes `rom.length ≤ 32768` and `pcReg.toNat < 32768`
    (no execution past `0x7FFF`). -/
def fetchRom (rom : Rom) (pc : BitVec 16) : BitVec 16 :=
  rom[pc.toNat]?.getD 0#16

/-- Hardware-compatible ROM bound predicate: ROM fits in 32K words (`≤ 2^15`). -/
def RomFits15Bit (rom : Rom) : Prop := rom.length ≤ 32768

/-- When `pcReg` has not wrapped past `0x7FFF`, 16-bit `pcReg` and 15-bit hardware `pc` pin agree. -/
theorem fetchRom_eq_pin_when_in_15bit (rom : Rom) (pc : BitVec 16) (h : pc.msb = false) :
    fetchRom rom pc = fetchRom rom ((pc.truncate 15).zeroExtend 16) := by
  have heq : (pc.truncate 15).zeroExtend 16 = pc := by bv_decide
  rw [heq]

/-- Execute a single Hack machine cycle against a ROM image and functional RAM. -/
def stepMachine (rom : Rom) (m : Machine) : Machine :=
  let instr := fetchRom rom m.cpu.pcReg
  let inp : HackInput :=
    { inM := m.ram (m.cpu.aReg.truncate 15)
      instruction := instr
      reset := false }
  let comb := evalComb m.cpu inp
  let cpu' := step m.cpu inp
  let ram' := if comb.writeM then updateRam m.ram comb.addressM comb.outM else m.ram
  { cpu := cpu', ram := ram' }

/-- Execute `n` cycles of the closed Hack machine starting from state `m`. -/
def runMachine (rom : Rom) : Nat → Machine → Machine
  | 0, m => m
  | n + 1, m => runMachine rom n (stepMachine rom m)

@[simp]
theorem updateRam_eq (ram : Ram) (addr : BitVec 15) (val : BitVec 16) :
    updateRam ram addr val addr = val := by
  simp [updateRam]

@[simp]
theorem updateRam_ne (ram : Ram) (addr other : BitVec 15) (val : BitVec 16)
    (h : other ≠ addr) :
    updateRam ram addr val other = ram other := by
  simp [updateRam, h]

theorem updateRam_ext_eq (ram : Ram) (addr : BitVec 15) (val : BitVec 16)
    (h : val = ram addr) :
    updateRam ram addr val = ram := by
  funext a
  by_cases ha : a = addr
  · subst ha; simp [updateRam, h]
  · simp [updateRam, ha]

/-- Executing `Instr.a v` at `m.cpu.pcReg` in `stepMachine` loads `0#1 ++ v` into `A`,
    preserves `D` and all of `RAM`, and advances `pcReg` by 1. -/
theorem stepMachine_instr_a (rom : Rom) (m : Machine) (v : BitVec 15)
    (hf : fetchRom rom m.cpu.pcReg = (Instr.a v).encode) :
    stepMachine rom m =
      { cpu := { aReg := 0#1 ++ v, dReg := m.cpu.dReg, pcReg := m.cpu.pcReg + 1#16 }
        ram := m.ram } := by
  have h := step_encode_a m.cpu v (m.ram (m.cpu.aReg.truncate 15))
  simp [stepMachine, hf, h.1, h.2]

/-- Executing `Instr.c useM comp dest jump` at `m.cpu.pcReg` in `stepMachine` updates
    the selected registers/RAM cell and branches according to `jump.eval`. -/
theorem stepMachine_instr_c (rom : Rom) (m : Machine)
    (useM : Bool) (comp : Comp) (dest : DestMask) (jump : JumpCond)
    (hf : fetchRom rom m.cpu.pcReg = (Instr.c useM comp dest jump).encode) :
    let yIn := if useM then m.ram (m.cpu.aReg.truncate 15) else m.cpu.aReg
    let val := comp.eval m.cpu.dReg yIn
    stepMachine rom m =
      { cpu :=
          { aReg  := if dest.a then val else m.cpu.aReg
            dReg  := if dest.d then val else m.cpu.dReg
            pcReg := if jump.eval val then m.cpu.aReg else m.cpu.pcReg + 1#16 }
        ram := if dest.m then updateRam m.ram (m.cpu.aReg.truncate 15) val else m.ram } := by
  have h := step_encode_c m.cpu useM comp dest jump (m.ram (m.cpu.aReg.truncate 15))
  rcases h with ⟨hOut, hWm, hAddr, _, hStep⟩
  simp [stepMachine, hf, hOut, hWm, hAddr, hStep]

theorem stepMachine_write_frame (rom : Rom) (m : Machine) (other : BitVec 15)
    (hne : other ≠ m.cpu.aReg.truncate 15) :
    (stepMachine rom m).ram other = m.ram other := by
  simp only [stepMachine, evalComb]
  split
  · exact updateRam_ne m.ram (m.cpu.aReg.truncate 15) other _ hne
  · rfl

theorem runMachine_add (rom : Rom) (k n : Nat) (m : Machine) :
    runMachine rom (k + n) m = runMachine rom n (runMachine rom k m) := by
  induction k generalizing m with
  | zero => simp [runMachine]
  | succ k' ih =>
    rw [Nat.succ_add]
    simp only [runMachine]
    exact ih (stepMachine rom m)

end HackCpuFormal.Hack
