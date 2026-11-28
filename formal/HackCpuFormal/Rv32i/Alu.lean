import Std.Tactic.BVDecide

namespace HackCpuFormal.Rv32i

/-! ### 4-Bit ALU Control Wire Constants (`rtl/rv32i/rv32i_types.vhd`) -/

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

/-! ### Algebraic RV32I ALU Operation Type & Codec -/

/-- The 12 canonical operations supported by the 32-bit RV32I ALU (`rtl/rv32i/rv32i_alu.vhd`). -/
inductive AluOp where
  | add
  | sub
  | sll
  | slt
  | sltu
  | xor
  | srl
  | sra
  | or
  | and
  | copyB
  | copyA
  deriving Repr, BEq, DecidableEq

def AluOp.toBits : AluOp → BitVec 4
  | .add   => ALU_ADD
  | .sub   => ALU_SUB
  | .sll   => ALU_SLL
  | .slt   => ALU_SLT
  | .sltu  => ALU_SLTU
  | .xor   => ALU_XOR
  | .srl   => ALU_SRL
  | .sra   => ALU_SRA
  | .or    => ALU_OR
  | .and   => ALU_AND
  | .copyB => ALU_COPY_B
  | .copyA => ALU_COPY_A

def AluOp.all : List AluOp :=
  [ .add, .sub, .sll, .slt, .sltu, .xor, .srl, .sra, .or, .and, .copyB, .copyA ]

def AluOp.ofBits? (code : BitVec 4) : Option AluOp :=
  AluOp.all.find? (fun op => op.toBits == code)

theorem AluOp.ofBits?_toBits (op : AluOp) :
    AluOp.ofBits? op.toBits = some op := by
  cases op <;> decide

theorem AluOp.toBits_ofBits? (code : BitVec 4) (op : AluOp) (h : AluOp.ofBits? code = some op) :
    op.toBits = code :=
  eq_of_beq (List.find?_some (p := fun (op' : AluOp) => op'.toBits == code) h)

/-- Pure mathematical evaluation of an `AluOp` on 32-bit operands `(a, b)`. -/
def AluOp.eval (op : AluOp) (a b : BitVec 32) : BitVec 32 :=
  let shamt := (b.truncate 5).toNat
  match op with
  | .add   => a + b
  | .sub   => a - b
  | .sll   => a <<< shamt
  | .slt   => if BitVec.slt a b then 1#32 else 0#32
  | .sltu  => if BitVec.ult a b then 1#32 else 0#32
  | .xor   => a ^^^ b
  | .srl   => a >>> shamt
  | .sra   => BitVec.sshiftRight a shamt
  | .or    => a ||| b
  | .and   => a &&& b
  | .copyB => b
  | .copyA => a

/-- Output bundle of the 32-bit RV32I ALU (`rtl/rv32i/rv32i_alu.vhd`). -/
structure Rv32iAluOut where
  result : BitVec 32
  zero   : Bool
  deriving Repr, BEq, DecidableEq

abbrev AluOut := Rv32iAluOut

/-- Pure wire-level specification of the 32-bit RV32I ALU (`rtl/rv32i/rv32i_alu.vhd`). -/
def rv32iAlu (a b : BitVec 32) (op : BitVec 4) : Rv32iAluOut :=
  let shamt := (b.truncate 5).toNat
  let res : BitVec 32 :=
    if op == ALU_ADD then a + b
    else if op == ALU_SUB then a - b
    else if op == ALU_SLL then a <<< shamt
    else if op == ALU_SLT then if BitVec.slt a b then 1#32 else 0#32
    else if op == ALU_SLTU then if BitVec.ult a b then 1#32 else 0#32
    else if op == ALU_XOR then a ^^^ b
    else if op == ALU_SRL then a >>> shamt
    else if op == ALU_SRA then BitVec.sshiftRight a shamt
    else if op == ALU_OR then a ||| b
    else if op == ALU_AND then a &&& b
    else if op == ALU_COPY_B then b
    else if op == ALU_COPY_A then a
    else 0#32
  { result := res, zero := res == 0#32 }

abbrev aluWire := rv32iAlu

/-! ### RV32I ALU Specification & Algebraic Invariant Theorems -/

/-- Master bridge theorem: `rv32iAlu` on `op.toBits` computes `op.eval a b` for all 12 `AluOp`s. -/
theorem rv32iAlu_toBits (op : AluOp) (a b : BitVec 32) :
    (rv32iAlu a b op.toBits).result = op.eval a b := by
  cases op <;> rfl

/-- Unassigned 4-bit ALU control codes (`12..15`) always output `0#32` with `zero = true`. -/
theorem rv32iAlu_unused_zero (a b : BitVec 32) (op : BitVec 4)
    (h : BitVec.ule 12#4 op = true) :
    rv32iAlu a b op = { result := 0#32, zero := true } := by
  have h0  : (op == ALU_ADD) = false := by simp only [ALU_ADD]; bv_decide
  have h1  : (op == ALU_SUB) = false := by simp only [ALU_SUB]; bv_decide
  have h2  : (op == ALU_SLL) = false := by simp only [ALU_SLL]; bv_decide
  have h3  : (op == ALU_SLT) = false := by simp only [ALU_SLT]; bv_decide
  have h4  : (op == ALU_SLTU) = false := by simp only [ALU_SLTU]; bv_decide
  have h5  : (op == ALU_XOR) = false := by simp only [ALU_XOR]; bv_decide
  have h6  : (op == ALU_SRL) = false := by simp only [ALU_SRL]; bv_decide
  have h7  : (op == ALU_SRA) = false := by simp only [ALU_SRA]; bv_decide
  have h8  : (op == ALU_OR) = false := by simp only [ALU_OR]; bv_decide
  have h9  : (op == ALU_AND) = false := by simp only [ALU_AND]; bv_decide
  have h10 : (op == ALU_COPY_B) = false := by simp only [ALU_COPY_B]; bv_decide
  have h11 : (op == ALU_COPY_A) = false := by simp only [ALU_COPY_A]; bv_decide
  simp [rv32iAlu, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11]

theorem rv32iAlu_zero_iff (a b : BitVec 32) (op : BitVec 4) :
    (rv32iAlu a b op).zero = true ↔ (rv32iAlu a b op).result = 0#32 := by
  simp [rv32iAlu]

theorem rv32iAlu_spec_add (a b : BitVec 32) :
    (rv32iAlu a b ALU_ADD).result = a + b := rfl

theorem rv32iAlu_spec_sub (a b : BitVec 32) :
    (rv32iAlu a b ALU_SUB).result = a - b := rfl

theorem rv32iAlu_spec_sll (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLL).result = a <<< (b.truncate 5).toNat := rfl

theorem rv32iAlu_spec_slt (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLT).result = (if BitVec.slt a b then 1#32 else 0#32) := rfl

theorem rv32iAlu_spec_sltu (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLTU).result = (if BitVec.ult a b then 1#32 else 0#32) := rfl

theorem rv32iAlu_spec_xor (a b : BitVec 32) :
    (rv32iAlu a b ALU_XOR).result = a ^^^ b := rfl

theorem rv32iAlu_spec_srl (a b : BitVec 32) :
    (rv32iAlu a b ALU_SRL).result = a >>> (b.truncate 5).toNat := rfl

theorem rv32iAlu_spec_sra (a b : BitVec 32) :
    (rv32iAlu a b ALU_SRA).result = BitVec.sshiftRight a (b.truncate 5).toNat := rfl

theorem rv32iAlu_spec_or (a b : BitVec 32) :
    (rv32iAlu a b ALU_OR).result = a ||| b := rfl

theorem rv32iAlu_spec_and (a b : BitVec 32) :
    (rv32iAlu a b ALU_AND).result = a &&& b := rfl

theorem rv32iAlu_copy_ops (a b : BitVec 32) :
    (rv32iAlu a b ALU_COPY_A).result = a ∧ (rv32iAlu a b ALU_COPY_B).result = b :=
  ⟨rfl, rfl⟩

theorem rv32iAlu_add_comm (a b : BitVec 32) :
    (rv32iAlu a b ALU_ADD).result = (rv32iAlu b a ALU_ADD).result := by
  simp only [rv32iAlu, ALU_ADD]; bv_decide

theorem rv32iAlu_add_assoc (a b c : BitVec 32) :
    (rv32iAlu (rv32iAlu a b ALU_ADD).result c ALU_ADD).result =
    (rv32iAlu a (rv32iAlu b c ALU_ADD).result ALU_ADD).result := by
  simp only [rv32iAlu, ALU_ADD]; bv_decide

theorem rv32iAlu_sub_self_zero (a : BitVec 32) :
    (rv32iAlu a a ALU_SUB).result = 0#32 ∧ (rv32iAlu a a ALU_SUB).zero = true := by
  simp only [rv32iAlu, ALU_ADD, ALU_SUB]; bv_decide

theorem rv32iAlu_slt_range (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLT).result = 0#32 ∨ (rv32iAlu a b ALU_SLT).result = 1#32 := by
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT]

theorem rv32iAlu_sltu_range (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLTU).result = 0#32 ∨ (rv32iAlu a b ALU_SLTU).result = 1#32 := by
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU]

theorem rv32iAlu_slt_irrefl (a : BitVec 32) :
    (rv32iAlu a a ALU_SLT).result = 0#32 ∧ (rv32iAlu a a ALU_SLTU).result = 0#32 := by
  have hs : BitVec.slt a a = false := by bv_decide
  have hu : BitVec.ult a a = false := by bv_decide
  simp [rv32iAlu_spec_slt, rv32iAlu_spec_sltu, hs, hu]

theorem rv32iAlu_shift_masks_low5 (a b : BitVec 32) :
    (rv32iAlu a b ALU_SLL).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SLL).result ∧
    (rv32iAlu a b ALU_SRL).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SRL).result ∧
    (rv32iAlu a b ALU_SRA).result = (rv32iAlu a (b &&& 0x1F#32) ALU_SRA).result := by
  have htr : (b &&& 0x1F#32).truncate 5 = b.truncate 5 := by bv_decide
  simp [rv32iAlu, ALU_ADD, ALU_SUB, ALU_SLL, ALU_SLT, ALU_SLTU, ALU_XOR, ALU_SRL, ALU_SRA, htr]

theorem rv32iAlu_shift_zero_id (a b : BitVec 32) (h : b.truncate 5 = 0#5) :
    (rv32iAlu a b ALU_SLL).result = a ∧
    (rv32iAlu a b ALU_SRL).result = a ∧
    (rv32iAlu a b ALU_SRA).result = a := by
  have hnat : (b.truncate 5).toNat = 0 := by rw [h]; rfl
  refine ⟨?_, ?_, ?_⟩
  · simp [rv32iAlu_spec_sll, hnat]
  · simp [rv32iAlu_spec_srl, hnat]
  · simp only [rv32iAlu_spec_sra, hnat]; bv_decide

end HackCpuFormal.Rv32i
