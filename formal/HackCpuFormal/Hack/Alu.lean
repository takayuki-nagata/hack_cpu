import Std.Tactic.BVDecide

namespace HackCpuFormal.Hack

/-- 6-bit Hack ALU control signals matching `rtl/hack/alu.vhd`. -/
structure AluCtrl where
  zx : Bool
  nx : Bool
  zy : Bool
  ny : Bool
  f  : Bool
  no : Bool
  deriving Repr, BEq, DecidableEq

/-- Construct `AluCtrl` from 6-bit `c` field where bit 5 is `c(0)=zx` and bit 0 is `c(5)=no`. -/
def AluCtrl.ofBits (c : BitVec 6) : AluCtrl :=
  { zx := c.getLsbD 5
    nx := c.getLsbD 4
    zy := c.getLsbD 3
    ny := c.getLsbD 2
    f  := c.getLsbD 1
    no := c.getLsbD 0 }

abbrev AluCtrl.ofBitVec := AluCtrl.ofBits

/-- Pack `AluCtrl` back into a 6-bit control vector `c1..c6` (`zx` at MSB, `no` at LSB). -/
def AluCtrl.toBits (ctrl : AluCtrl) : BitVec 6 :=
  (if ctrl.zx then 1#1 else 0#1) ++
  (if ctrl.nx then 1#1 else 0#1) ++
  (if ctrl.zy then 1#1 else 0#1) ++
  (if ctrl.ny then 1#1 else 0#1) ++
  (if ctrl.f  then 1#1 else 0#1) ++
  (if ctrl.no then 1#1 else 0#1)

theorem AluCtrl.toBits_ofBits (c : BitVec 6) :
    (AluCtrl.ofBits c).toBits = c := by
  simp only [AluCtrl.ofBits, AluCtrl.toBits]
  bv_decide

theorem AluCtrl.ofBits_toBits (ctrl : AluCtrl) :
    AluCtrl.ofBits ctrl.toBits = ctrl := by
  cases ctrl with
  | mk zx nx zy ny f no =>
    cases zx <;> cases nx <;> cases zy <;> cases ny <;> cases f <;> cases no <;> decide

/-- Output bundle of the 16-bit Hack ALU (`rtl/hack/alu.vhd`). -/
structure AluOutput where
  out : BitVec 16
  zr  : Bool
  ng  : Bool
  deriving Repr, BEq, DecidableEq

/-- Pure specification of the 16-bit Hack ALU (`rtl/hack/alu.vhd`). -/
def alu (x y : BitVec 16) (ctrl : AluCtrl) : AluOutput :=
  let x1 := if ctrl.zx then 0#16 else x
  let x2 := if ctrl.nx then ~~~x1 else x1
  let y1 := if ctrl.zy then 0#16 else y
  let y2 := if ctrl.ny then ~~~y1 else y1
  let fOut := if ctrl.f then x2 + y2 else x2 &&& y2
  let out := if ctrl.no then ~~~fOut else fOut
  { out := out
    zr  := out == 0#16
    ng  := out.msb }

/-! ### Algebraic Specification of the 18 Canonical Nand2Tetris Hack ALU Computations -/

/-- The 18 canonical computation operations defined by the Nand2Tetris Hack ISA. -/
inductive Comp where
  | zero
  | one
  | negOne
  | x
  | y
  | notX
  | notY
  | negX
  | negY
  | xPlusOne
  | yPlusOne
  | xMinusOne
  | yMinusOne
  | xPlusY
  | xMinusY
  | yMinusX
  | xAndY
  | xOrY
  deriving Repr, BEq, DecidableEq

/-- Encode a canonical `Comp` into its 6-bit Hack `c1..c6` control code. -/
def Comp.toBits : Comp → BitVec 6
  | .zero      => 0b101010#6
  | .one       => 0b111111#6
  | .negOne    => 0b111010#6
  | .x         => 0b001100#6
  | .y         => 0b110000#6
  | .notX      => 0b001101#6
  | .notY      => 0b110001#6
  | .negX      => 0b001111#6
  | .negY      => 0b110011#6
  | .xPlusOne  => 0b011111#6
  | .yPlusOne  => 0b110111#6
  | .xMinusOne => 0b001110#6
  | .yMinusOne => 0b110010#6
  | .xPlusY    => 0b000010#6
  | .xMinusY   => 0b010011#6
  | .yMinusX   => 0b000111#6
  | .xAndY     => 0b000000#6
  | .xOrY      => 0b010101#6

/-- Enumeration of all 18 canonical `Comp` operations. -/
def Comp.all : List Comp :=
  [ .zero, .one, .negOne, .x, .y, .notX, .notY, .negX, .negY,
    .xPlusOne, .yPlusOne, .xMinusOne, .yMinusOne,
    .xPlusY, .xMinusY, .yMinusX, .xAndY, .xOrY ]

/-- Decode a 6-bit Hack `c1..c6` control code into a canonical `Comp`, if valid in the Hack ISA. -/
def Comp.ofBits? (c : BitVec 6) : Option Comp :=
  Comp.all.find? (fun op => op.toBits == c)

/-- High-level mathematical specification of each canonical `Comp` on 16-bit operands `(x, y)`. -/
def Comp.eval (op : Comp) (x y : BitVec 16) : BitVec 16 :=
  match op with
  | .zero      => 0#16
  | .one       => 1#16
  | .negOne    => -1#16
  | .x         => x
  | .y         => y
  | .notX      => ~~~x
  | .notY      => ~~~y
  | .negX      => -x
  | .negY      => -y
  | .xPlusOne  => x + 1#16
  | .yPlusOne  => y + 1#16
  | .xMinusOne => x - 1#16
  | .yMinusOne => y - 1#16
  | .xPlusY    => x + y
  | .xMinusY   => x - y
  | .yMinusX   => y - x
  | .xAndY     => x &&& y
  | .xOrY      => x ||| y

/-- Standard 18 Nand2Tetris Hack `comp` codes (6 bits). -/
def standardComps : List (BitVec 6) :=
  Comp.all.map Comp.toBits

/-- Check whether a 6-bit `c` field is one of the 18 standard Nand2Tetris Hack `comp` codes. -/
def isStandardComp (c : BitVec 6) : Bool :=
  (Comp.ofBits? c).isSome

theorem Comp.ofBits?_toBits (op : Comp) :
    Comp.ofBits? op.toBits = some op := by
  cases op <;> decide

theorem Comp.toBits_ofBits? (c : BitVec 6) (op : Comp) (h : Comp.ofBits? c = some op) :
    op.toBits = c :=
  eq_of_beq (List.find?_some (p := fun (op' : Comp) => op'.toBits == c) h)

theorem Comp.isStandardComp_toBits (op : Comp) :
    isStandardComp op.toBits = true := by
  simp [isStandardComp, Comp.ofBits?_toBits]

theorem Comp.all_complete_and_unique :
    Comp.all.length = 18 ∧ Comp.all.Nodup ∧
    standardComps.length = 18 ∧ standardComps.Nodup ∧
    standardComps.all isStandardComp = true := by
  decide

/-! ### Flag Invariants & Signed 16-Bit Trichotomy -/

theorem alu_zr_iff (x y : BitVec 16) (ctrl : AluCtrl) :
    (alu x y ctrl).zr = true ↔ (alu x y ctrl).out = 0#16 := by
  simp [alu]

theorem alu_ng_iff (x y : BitVec 16) (ctrl : AluCtrl) :
    (alu x y ctrl).ng = true ↔ (alu x y ctrl).out.msb = true := by
  simp [alu]

/-- `ng` is true if and only if the ALU result is strictly negative in 16-bit two's complement. -/
theorem alu_ng_iff_slt (x y : BitVec 16) (ctrl : AluCtrl) :
    (alu x y ctrl).ng = BitVec.slt (alu x y ctrl).out 0#16 := by
  simp only [alu]
  bv_decide

/-- `!zr && !ng` is true if and only if the ALU result is strictly positive in 16-bit two's complement. -/
theorem alu_pos_iff_slt (x y : BitVec 16) (ctrl : AluCtrl) :
    (!(alu x y ctrl).zr && !(alu x y ctrl).ng) = BitVec.slt 0#16 (alu x y ctrl).out := by
  simp only [alu]
  bv_decide

/-- `zr` and `ng` flags are mutually exclusive for all inputs and control bits. -/
theorem alu_zr_ng_mutex (x y : BitVec 16) (ctrl : AluCtrl) :
    ¬ ((alu x y ctrl).zr = true ∧ (alu x y ctrl).ng = true) := by
  intro ⟨hzr, hng⟩
  rw [alu_zr_iff] at hzr
  rw [alu_ng_iff, hzr] at hng
  simp at hng

/-- Exhaustive and mutually exclusive 3-way flag partition (zero, negative, strictly positive). -/
theorem alu_flags_trichotomy (x y : BitVec 16) (ctrl : AluCtrl) :
    let r := alu x y ctrl
    (r.zr = true  ∧ r.ng = false ∧ BitVec.slt 0#16 r.out = false) ∨
    (r.zr = false ∧ r.ng = true  ∧ BitVec.slt 0#16 r.out = false) ∨
    (r.zr = false ∧ r.ng = false ∧ BitVec.slt 0#16 r.out = true) := by
  simp only [alu]
  bv_decide

/-! ### Complete Nand2Tetris Hack ISA 18 Standard ALU Operations (Master Theorem & Corollaries) -/

/-- Master soundness theorem: For all 18 canonical Hack `Comp` operations and all `2^32` input pairs,
    the gate-level 6-control-bit Hack ALU computes `op.eval x y`. -/
theorem alu_comp_correct (op : Comp) (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBits op.toBits)).out = op.eval x y := by
  cases op <;> (simp only [Comp.toBits, Comp.eval, alu, AluCtrl.ofBits]; bv_decide)

theorem alu_spec_zero (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b101010#6)).out = 0#16 :=
  alu_comp_correct .zero x y

theorem alu_spec_one (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b111111#6)).out = 1#16 :=
  alu_comp_correct .one x y

theorem alu_spec_neg_one (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b111010#6)).out = (-1#16) :=
  alu_comp_correct .negOne x y

theorem alu_spec_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001100#6)).out = x :=
  alu_comp_correct .x x y

theorem alu_spec_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110000#6)).out = y :=
  alu_comp_correct .y x y

theorem alu_spec_not_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001101#6)).out = ~~~x :=
  alu_comp_correct .notX x y

theorem alu_spec_not_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110001#6)).out = ~~~y :=
  alu_comp_correct .notY x y

theorem alu_spec_neg_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001111#6)).out = -x :=
  alu_comp_correct .negX x y

theorem alu_spec_neg_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110011#6)).out = -y :=
  alu_comp_correct .negY x y

theorem alu_spec_x_plus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b011111#6)).out = x + 1#16 :=
  alu_comp_correct .xPlusOne x y

theorem alu_spec_y_plus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110111#6)).out = y + 1#16 :=
  alu_comp_correct .yPlusOne x y

theorem alu_spec_x_minus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001110#6)).out = x - 1#16 :=
  alu_comp_correct .xMinusOne x y

theorem alu_spec_y_minus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110010#6)).out = y - 1#16 :=
  alu_comp_correct .yMinusOne x y

theorem alu_spec_x_plus_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000010#6)).out = x + y :=
  alu_comp_correct .xPlusY x y

theorem alu_spec_x_minus_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b010011#6)).out = x - y :=
  alu_comp_correct .xMinusY x y

theorem alu_spec_y_minus_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000111#6)).out = y - x :=
  alu_comp_correct .yMinusX x y

theorem alu_spec_x_and_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000000#6)).out = x &&& y :=
  alu_comp_correct .xAndY x y

theorem alu_spec_x_or_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b010101#6)).out = x ||| y :=
  alu_comp_correct .xOrY x y

end HackCpuFormal.Hack
