import Std.Tactic.BVDecide
import HackCpuFormal.Hack.Types

namespace HackCpuFormal.Hack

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

/-! ### Flag Invariants -/

theorem alu_zr_iff (x y : BitVec 16) (ctrl : AluCtrl) :
    (alu x y ctrl).zr = true ↔ (alu x y ctrl).out = 0#16 := by
  simp [alu]

theorem alu_ng_iff (x y : BitVec 16) (ctrl : AluCtrl) :
    (alu x y ctrl).ng = true ↔ (alu x y ctrl).out.msb = true := by
  simp [alu]

/-- `zr` and `ng` flags are mutually exclusive for all inputs and control bits. -/
theorem alu_zr_ng_mutex (x y : BitVec 16) (ctrl : AluCtrl) :
    ¬ ((alu x y ctrl).zr = true ∧ (alu x y ctrl).ng = true) := by
  intro ⟨hzr, hng⟩
  rw [alu_zr_iff] at hzr
  rw [alu_ng_iff, hzr] at hng
  simp at hng

/-! ### Complete Nand2Tetris Hack ISA 18 Standard ALU Operations (Proven via `bv_decide`) -/

theorem alu_spec_zero (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b101010#6)).out = 0#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_one (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b111111#6)).out = 1#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_neg_one (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b111010#6)).out = (-1#16) := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001100#6)).out = x := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110000#6)).out = y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_not_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001101#6)).out = ~~~x := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_not_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110001#6)).out = ~~~y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_neg_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001111#6)).out = -x := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_neg_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110011#6)).out = -y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_plus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b011111#6)).out = x + 1#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_y_plus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110111#6)).out = y + 1#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_minus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b001110#6)).out = x - 1#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_y_minus_1 (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b110010#6)).out = y - 1#16 := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_plus_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000010#6)).out = x + y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_minus_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b010011#6)).out = x - y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_y_minus_x (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000111#6)).out = y - x := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_and_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b000000#6)).out = x &&& y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

theorem alu_spec_x_or_y (x y : BitVec 16) :
    (alu x y (AluCtrl.ofBitVec 0b010101#6)).out = x ||| y := by
  simp only [alu, AluCtrl.ofBitVec]; bv_decide

end HackCpuFormal.Hack
