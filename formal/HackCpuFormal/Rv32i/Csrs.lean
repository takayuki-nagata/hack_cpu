import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Types

namespace HackCpuFormal.Rv32i

def MISA_VALUE : BitVec 32 := 0x40000100#32

def buildMip (timerIrq extIrq swIrq : Bool) : BitVec 32 :=
  let b7  : BitVec 32 := if timerIrq then (1#32 <<< 7) else 0#32
  let b11 : BitVec 32 := if extIrq   then (1#32 <<< 11) else 0#32
  let b3  : BitVec 32 := if swIrq    then (1#32 <<< 3) else 0#32
  b7 ||| b11 ||| b3

def isIrqPending (csrs : CsrState) (timerIrq extIrq swIrq : Bool) : Bool :=
  let globalMie := csrs.mstatus.getLsbD 3
  let pending := csrs.mie &&& buildMip timerIrq extIrq swIrq
  globalMie && (pending.getLsbD 7 || pending.getLsbD 11 || pending.getLsbD 3)

def readCsr (csrs : CsrState) (addr : BitVec 12) (timerIrq extIrq swIrq : Bool) : BitVec 32 :=
  if addr == CSR_MSTATUS then csrs.mstatus
  else if addr == CSR_MISA then MISA_VALUE
  else if addr == CSR_MIE then csrs.mie
  else if addr == CSR_MTVEC then csrs.mtvec
  else if addr == CSR_MSCRATCH then csrs.mscratch
  else if addr == CSR_MEPC then csrs.mepc
  else if addr == CSR_MCAUSE then csrs.mcause
  else if addr == CSR_MTVAL then csrs.mtval
  else if addr == CSR_MIP then buildMip timerIrq extIrq swIrq
  else 0#32

private def setBit32 (v : BitVec 32) (idx : Nat) (b : Bool) : BitVec 32 :=
  let mask : BitVec 32 := 1#32 <<< idx
  if b then v ||| mask else v &&& (~~~mask)

def stepCsrs (csrs : CsrState) (reset : Bool)
    (addr : BitVec 12) (wdata : BitVec 32) (csrOp : BitVec 3)
    (trapEntry : Bool) (trapCause trapPc trapVal : BitVec 32) (trapReturn : Bool)
    (timerIrq extIrq swIrq : Bool) : CsrState :=
  if reset then
    {}
  else if trapEntry then
    let oldMie := csrs.mstatus.getLsbD 3
    let mstatus1 := setBit32 csrs.mstatus 7 oldMie
    let mstatus2 := setBit32 mstatus1 3 false
    { csrs with
      mepc    := trapPc
      mcause  := trapCause
      mtval   := trapVal
      mstatus := mstatus2 }
  else if trapReturn then
    let oldMpie := csrs.mstatus.getLsbD 7
    let mstatus1 := setBit32 csrs.mstatus 3 oldMpie
    let mstatus2 := setBit32 mstatus1 7 true
    { csrs with mstatus := mstatus2 }
  else if csrOp != 0b000#3 then
    let rval := readCsr csrs addr timerIrq extIrq swIrq
    let wval :=
      if csrOp == FUNCT3_CSRRW || csrOp == FUNCT3_CSRRWI then wdata
      else if csrOp == FUNCT3_CSRRS || csrOp == FUNCT3_CSRRSI then rval ||| wdata
      else if csrOp == FUNCT3_CSRRC || csrOp == FUNCT3_CSRRCI then rval &&& (~~~wdata)
      else rval
    if addr == CSR_MSTATUS then { csrs with mstatus := wval }
    else if addr == CSR_MIE then { csrs with mie := wval }
    else if addr == CSR_MTVEC then { csrs with mtvec := wval }
    else if addr == CSR_MSCRATCH then { csrs with mscratch := wval }
    else if addr == CSR_MEPC then { csrs with mepc := wval }
    else if addr == CSR_MCAUSE then { csrs with mcause := wval }
    else if addr == CSR_MTVAL then { csrs with mtval := wval }
    else csrs
  else
    csrs

/-! ### CSR & Trap Unit Invariants -/

/-- `misa` is strictly read-only and always reads as RV32I (`0x40000100`). -/
theorem csr_misa_readonly (csrs : CsrState) (t e s : Bool) :
    readCsr csrs CSR_MISA t e s = MISA_VALUE := by
  simp [readCsr, CSR_MSTATUS, CSR_MISA]

/-- Trap entry saves `trapPc` into `mepc`, disables global `MIE` (bit 3),
    and copies previous `MIE` into `MPIE` (bit 7). -/
theorem trap_entry_updates_mstatus_and_mepc (csrs : CsrState)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (ret t e s : Bool) :
    let next := stepCsrs csrs false addr wdata op true cause pc val ret t e s
    next.mepc = pc ∧
    next.mcause = cause ∧
    next.mstatus.getLsbD 3 = false ∧
    next.mstatus.getLsbD 7 = csrs.mstatus.getLsbD 3 := by
  simp only [stepCsrs, setBit32, Bool.false_eq_true, ↓reduceIte]
  refine ⟨trivial, trivial, ?_, ?_⟩ <;> bv_decide

/-- `MRET` restores `MIE` (bit 3) from `MPIE` (bit 7) and sets `MPIE` to 1. -/
theorem mret_restores_mie (csrs : CsrState)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (t e s : Bool) :
    let next := stepCsrs csrs false addr wdata op false cause pc val true t e s
    next.mstatus.getLsbD 3 = csrs.mstatus.getLsbD 7 ∧
    next.mstatus.getLsbD 7 = true := by
  simp only [stepCsrs, setBit32, Bool.false_eq_true, ↓reduceIte]
  constructor <;> bv_decide

end HackCpuFormal.Rv32i
