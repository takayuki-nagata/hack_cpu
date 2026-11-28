import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Alu

namespace HackCpuFormal.Hack

/-! ### Algebraic Destination, Jump, and Instruction AST -/

/-- 3-bit destination mask (`d1=A`, `d2=D`, `d3=M`) of a Hack C-instruction. -/
structure DestMask where
  a : Bool := false
  d : Bool := false
  m : Bool := false
  deriving Repr, BEq, DecidableEq

def DestMask.ofBits (bits : BitVec 3) : DestMask :=
  { a := bits.getLsbD 2
    d := bits.getLsbD 1
    m := bits.getLsbD 0 }

def DestMask.toBits (dm : DestMask) : BitVec 3 :=
  (if dm.a then 1#1 else 0#1) ++
  (if dm.d then 1#1 else 0#1) ++
  (if dm.m then 1#1 else 0#1)

theorem DestMask.toBits_ofBits (bits : BitVec 3) :
    (DestMask.ofBits bits).toBits = bits := by
  simp only [DestMask.ofBits, DestMask.toBits]
  bv_decide

theorem DestMask.ofBits_toBits (dm : DestMask) :
    DestMask.ofBits dm.toBits = dm := by
  cases dm with
  | mk a d m => cases a <;> cases d <;> cases m <;> decide

/-- The 8 branch/jump conditions (`j1=<0`, `j2==0`, `j3=>0`) of a Hack C-instruction. -/
inductive JumpCond where
  | null
  | jgt
  | jeq
  | jge
  | jlt
  | jne
  | jle
  | jmp
  deriving Repr, BEq, DecidableEq

def JumpCond.toBits : JumpCond → BitVec 3
  | .null => 0b000#3
  | .jgt  => 0b001#3
  | .jeq  => 0b010#3
  | .jge  => 0b011#3
  | .jlt  => 0b100#3
  | .jne  => 0b101#3
  | .jle  => 0b110#3
  | .jmp  => 0b111#3

def JumpCond.ofBits (bits : BitVec 3) : JumpCond :=
  if bits == 0b000#3 then .null
  else if bits == 0b001#3 then .jgt
  else if bits == 0b010#3 then .jeq
  else if bits == 0b011#3 then .jge
  else if bits == 0b100#3 then .jlt
  else if bits == 0b101#3 then .jne
  else if bits == 0b110#3 then .jle
  else .jmp

theorem JumpCond.ofBits_toBits (jc : JumpCond) :
    JumpCond.ofBits jc.toBits = jc := by
  cases jc <;> decide

theorem JumpCond.toBits_ofBits (bits : BitVec 3) :
    (JumpCond.ofBits bits).toBits = bits := by
  simp only [JumpCond.ofBits, JumpCond.toBits]
  bv_decide

/-- Canonical algebraic instruction AST of the 16-bit Hack ISA. -/
inductive Instr where
  | a (val : BitVec 15)
  | c (useM : Bool) (comp : Comp) (dest : DestMask) (jump : JumpCond)
  deriving Repr, BEq, DecidableEq

/-- Encode an A-instruction `0 vvvvvvvvvvvvvvv` from a 15-bit value. -/
def mkAInstr (v : BitVec 15) : BitVec 16 :=
  0#1 ++ v

/-- Encode a C-instruction `111 a c1..c6 d1..d3 j1..j3` from raw bitfields. -/
def mkCInstr (a : Bool) (c : BitVec 6) (d : BitVec 3) (j : BitVec 3) : BitVec 16 :=
  let aBv : BitVec 1 := if a then 1#1 else 0#1
  0b111#3 ++ aBv ++ c ++ d ++ j

/-- Encode a canonical algebraic `Instr` into a 16-bit Hack machine word. -/
def Instr.encode : Instr → BitVec 16
  | .a v => mkAInstr v
  | .c useM comp dest jump => mkCInstr useM comp.toBits dest.toBits jump.toBits

/-- Parse a 16-bit machine word into a canonical Hack `Instr` if it has a valid prefix (`0` or `111`)
    and a valid ISA `comp` field (`isStandardComp`). -/
def Instr.decode? (w : BitVec 16) : Option Instr :=
  if w.msb == false then
    some (.a (w.truncate 15))
  else if w.extractLsb' 13 3 == 0b111#3 then
    match Comp.ofBits? (w.extractLsb' 6 6) with
    | some comp =>
      some (.c (w.getLsbD 12)
               comp
               (DestMask.ofBits (w.extractLsb' 3 3))
               (JumpCond.ofBits (w.extractLsb' 0 3)))
    | none => none
  else
    none

/-- Predicate characterizing valid 16-bit Hack ISA machine instructions (emitted by `has`). -/
def isValidInstr (w : BitVec 16) : Bool :=
  (Instr.decode? w).isSome

/-! ### Wire-Level Decoder Specification (`rtl/hack/decode.vhd`) -/

/-- Decoded Hack instruction wire signals matching `rtl/hack/decode.vhd`. -/
structure DecodedInstr where
  i : Bool
  v : BitVec 15
  a : Bool
  c : BitVec 6   -- MSB=c(0)=zx ... LSB=c(5)=no
  d : BitVec 3   -- MSB=d(0)=A, bit1=d(1)=D, LSB=d(2)=M
  j : BitVec 3   -- MSB=j(0)=<0, bit1=j(1)==0, LSB=j(2)=>0
  deriving Repr, BEq, DecidableEq

abbrev WireDecoded := DecodedInstr

/-- Pure specification of the Hack instruction decoder (`rtl/hack/decode.vhd`). -/
def decode (instruction : BitVec 16) : DecodedInstr :=
  if instruction.msb == false then
    -- A-instruction: 0 vvvvvvvvvvvvvvv
    { i := false
      v := instruction.truncate 15
      a := false
      c := 0#6
      d := 0#3
      j := 0#3 }
  else
    -- C-instruction: 1xx a c1c2c3c4c5c6 d1d2d3 j1j2j3
    { i := true
      v := 0#15
      a := instruction.getLsbD 12
      c := instruction.extractLsb' 6 6
      d := instruction.extractLsb' 3 3
      j := instruction.extractLsb' 0 3 }

abbrev decodeWire := decode

/-! ### Wire Decoder & Algebraic Codec Theorems -/

/-- The `i` output bit of `decode` equals the instruction MSB (`false` = A-instr, `true` = C-instr). -/
theorem decode_i_eq_msb (inst : BitVec 16) :
    (decode inst).i = inst.msb := by
  cases h : inst.msb <;> simp [decode, h]

theorem decode_a_instr (inst : BitVec 16) (h : inst.msb = false) :
    decode inst =
      { i := false, v := inst.truncate 15, a := false, c := 0#6, d := 0#3, j := 0#3 } := by
  simp [decode, h]

theorem decode_c_instr (inst : BitVec 16) (h : inst.msb = true) :
    decode inst =
      { i := true
        v := 0#15
        a := inst.getLsbD 12
        c := inst.extractLsb' 6 6
        d := inst.extractLsb' 3 3
        j := inst.extractLsb' 0 3 } := by
  simp [decode, h]

/-- An A-instruction clears all control, destination, and jump bits. -/
theorem decode_a_no_write_no_jump (inst : BitVec 16) (h : inst.msb = false) :
    (decode inst).a = false ∧ (decode inst).c = 0#6 ∧
    (decode inst).d = 0#3 ∧ (decode inst).j = 0#3 := by
  simp [decode, h]

/-- Bit-level equivalence: A-instruction `v` preserves bits [14:0] identically. -/
theorem decode_a_value_roundtrip (inst : BitVec 16) (h : inst.msb = false) :
    (0#1 ++ (decode inst).v) = inst := by
  simp only [decode, h, beq_self_eq_true, ↓reduceIte]
  bv_decide

/-- Decoding an encoded A-instruction `mkAInstr v` recovers `v` with `i = false`. -/
theorem decode_mkAInstr (v : BitVec 15) :
    decode (mkAInstr v) =
      { i := false, v := v, a := false, c := 0#6, d := 0#3, j := 0#3 } := by
  have hmsb : (mkAInstr v).msb = false := by simp only [mkAInstr]; bv_decide
  have htr : (mkAInstr v).truncate 15 = v := by simp only [mkAInstr]; bv_decide
  simp [decode, hmsb, htr]

/-- Decoding an encoded C-instruction `mkCInstr a c d j` recovers every field. -/
theorem decode_mkCInstr (a : Bool) (c : BitVec 6) (d j : BitVec 3) :
    decode (mkCInstr a c d j) =
      { i := true, v := 0#15, a := a, c := c, d := d, j := j } := by
  have hmsb : (mkCInstr a c d j).msb = true := by simp only [mkCInstr]; bv_decide
  have ha : (mkCInstr a c d j).getLsbD 12 = a := by cases a <;> (simp only [mkCInstr]; bv_decide)
  have hc : (mkCInstr a c d j).extractLsb' 6 6 = c := by cases a <;> (simp only [mkCInstr]; bv_decide)
  have hd : (mkCInstr a c d j).extractLsb' 3 3 = d := by cases a <;> (simp only [mkCInstr]; bv_decide)
  have hj : (mkCInstr a c d j).extractLsb' 0 3 = j := by cases a <;> (simp only [mkCInstr]; bv_decide)
  simp only [decode, hmsb, ha, hc, hd, hj]; rfl

/-- Any 16-bit word with prefix `111` in bits [15:13] roundtrips through `decode` and `mkCInstr`. -/
theorem mkCInstr_decode_roundtrip (inst : BitVec 16)
    (hp : inst.extractLsb' 13 3 = 0b111#3) :
    let dec := decode inst
    mkCInstr dec.a dec.c dec.d dec.j = inst := by
  have hmsb : inst.msb = true := by bv_decide
  have h : (if inst.msb == false then
              { i := false, v := inst.truncate 15, a := false, c := 0#6, d := 0#3, j := 0#3 : DecodedInstr }
            else
              { i := true, v := 0#15, a := inst.getLsbD 12, c := inst.extractLsb' 6 6,
                d := inst.extractLsb' 3 3, j := inst.extractLsb' 0 3 }) =
           { i := true, v := 0#15, a := inst.getLsbD 12, c := inst.extractLsb' 6 6,
             d := inst.extractLsb' 3 3, j := inst.extractLsb' 0 3 } := by
    simp [hmsb]
  dsimp only [decode]
  rw [h]
  simp only [mkCInstr]
  bv_decide

/-- Wire-level `decode` ignores unused prefix bits [14:13] on any C-instruction (`msb = true`). -/
theorem decode_c_prefix_irrelevant (w1 w2 : BitVec 16)
    (h1 : w1.msb = true) (h2 : w2.msb = true)
    (hlow : w1.truncate 13 = w2.truncate 13) :
    decode w1 = decode w2 := by
  have ha : w1.getLsbD 12 = w2.getLsbD 12 := by bv_decide
  have hc : w1.extractLsb' 6 6 = w2.extractLsb' 6 6 := by bv_decide
  have hd : w1.extractLsb' 3 3 = w2.extractLsb' 3 3 := by bv_decide
  have hj : w1.extractLsb' 0 3 = w2.extractLsb' 0 3 := by bv_decide
  rw [decode_c_instr w1 h1, decode_c_instr w2 h2, ha, hc, hd, hj]

/-- Exact roundtrip theorem for the canonical algebraic `Instr` codec: `decode? (encode i) = some i`. -/
theorem Instr.decode?_encode (i : Instr) :
    Instr.decode? i.encode = some i := by
  cases i with
  | a v =>
    have hmsb : (mkAInstr v).msb = false := by simp only [mkAInstr]; bv_decide
    have htr : (mkAInstr v).truncate 15 = v := by simp only [mkAInstr]; bv_decide
    simp [Instr.encode, Instr.decode?, hmsb, htr]
  | c useM comp dest jump =>
    have hmsb : (mkCInstr useM comp.toBits dest.toBits jump.toBits).msb = true := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    have hpref : (mkCInstr useM comp.toBits dest.toBits jump.toBits).extractLsb' 13 3 = 0b111#3 := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    have ha : (mkCInstr useM comp.toBits dest.toBits jump.toBits).getLsbD 12 = useM := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    have hc : (mkCInstr useM comp.toBits dest.toBits jump.toBits).extractLsb' 6 6 = comp.toBits := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    have hd : (mkCInstr useM comp.toBits dest.toBits jump.toBits).extractLsb' 3 3 = dest.toBits := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    have hj : (mkCInstr useM comp.toBits dest.toBits jump.toBits).extractLsb' 0 3 = jump.toBits := by
      cases useM <;> (simp only [mkCInstr]; bv_decide)
    simp only [Instr.encode, Instr.decode?, hmsb, hpref, ha, hc, hd, hj,
               Comp.ofBits?_toBits, DestMask.ofBits_toBits, JumpCond.ofBits_toBits]
    rfl

/-- Converse roundtrip theorem: if `Instr.decode? w = some i`, then `i.encode = w`. -/
theorem Instr.encode_decode? (w : BitVec 16) (i : Instr) (h : Instr.decode? w = some i) :
    i.encode = w := by
  unfold Instr.decode? at h
  cases hmsb : w.msb
  · simp [hmsb] at h
    subst h
    simp only [Instr.encode, mkAInstr]
    bv_decide
  · by_cases hpref : w.extractLsb' 13 3 = 0b111#3
    · cases hcomp : Comp.ofBits? (w.extractLsb' 6 6) with
      | none => simp [hmsb, hpref, hcomp] at h
      | some comp =>
        have h_eq :
            Instr.c (w.getLsbD 12) comp
              (DestMask.ofBits (w.extractLsb' 3 3))
              (JumpCond.ofBits (w.extractLsb' 0 3)) = i := by
          simpa [hmsb, hpref, hcomp] using h
        subst h_eq
        have hc := Comp.toBits_ofBits? (w.extractLsb' 6 6) comp hcomp
        simp only [Instr.encode, hc, DestMask.toBits_ofBits, JumpCond.toBits_ofBits, mkCInstr]
        bv_decide
    · have hpf : (w.extractLsb' 13 3 == 0b111#3) = false := beq_eq_false_iff_ne.mpr hpref
      simp [hmsb, hpf] at h

/-- Every encoded canonical `Instr` is a valid Hack instruction. -/
theorem Instr.isValid_encode (i : Instr) :
    isValidInstr i.encode = true := by
  simp [isValidInstr, Instr.decode?_encode]

theorem mkAInstr_valid (v : BitVec 15) :
    isValidInstr (mkAInstr v) = true :=
  Instr.isValid_encode (.a v)

theorem mkCInstr_valid (useM : Bool) (comp : Comp) (d j : BitVec 3) :
    isValidInstr (mkCInstr useM comp.toBits d j) = true := by
  have h : mkCInstr useM comp.toBits d j =
      (Instr.c useM comp (DestMask.ofBits d) (JumpCond.ofBits j)).encode := by
    simp [Instr.encode, DestMask.toBits_ofBits, JumpCond.toBits_ofBits]
  rw [h]
  exact Instr.isValid_encode _

/-- Equivalently, `isValidInstr w = true` iff `w` is an A-instruction (`msb = false`) or
    a `111`-prefixed C-instruction with `isStandardComp (w[11:6]) = true`. -/
theorem isValidInstr_iff (w : BitVec 16) :
    isValidInstr w = true ↔
      (w.msb = false ∨ (w.extractLsb' 13 3 = 0b111#3 ∧ isStandardComp (w.extractLsb' 6 6) = true)) := by
  unfold isValidInstr Instr.decode? isStandardComp
  cases hmsb : w.msb
  · simp
  · by_cases hp : w.extractLsb' 13 3 = 0b111#3
    · simp only [hp, beq_self_eq_true]
      cases Comp.ofBits? (w.extractLsb' 6 6) <;> simp
    · have hpf : (w.extractLsb' 13 3 == 0b111#3) = false := beq_eq_false_iff_ne.mpr hp
      simp [hp, hpf]

end HackCpuFormal.Hack
