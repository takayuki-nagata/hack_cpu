import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Decode

namespace HackCpuFormal.Rv32i

/-! ### Machine-Mode CSR Addresses & Algebraic Identifiers (`rtl/rv32i/rv32i_csrs.vhd`) -/

def CSR_MSTATUS  : BitVec 12 := 0x300#12
def CSR_MISA     : BitVec 12 := 0x301#12
def CSR_MIE      : BitVec 12 := 0x304#12
def CSR_MTVEC    : BitVec 12 := 0x305#12
def CSR_MSCRATCH : BitVec 12 := 0x340#12
def CSR_MEPC     : BitVec 12 := 0x341#12
def CSR_MCAUSE   : BitVec 12 := 0x342#12
def CSR_MTVAL    : BitVec 12 := 0x343#12
def CSR_MIP      : BitVec 12 := 0x344#12

def MISA_VALUE   : BitVec 32 := 0x40000100#32

/-- Canonical algebraic identifier for the 9 implemented Machine-Mode CSRs. -/
inductive CsrId where
  | mstatus
  | misa
  | mie
  | mtvec
  | mscratch
  | mepc
  | mcause
  | mtval
  | mip
  deriving Repr, BEq, DecidableEq

def CsrId.toAddr : CsrId → BitVec 12
  | .mstatus  => CSR_MSTATUS
  | .misa     => CSR_MISA
  | .mie      => CSR_MIE
  | .mtvec    => CSR_MTVEC
  | .mscratch => CSR_MSCRATCH
  | .mepc     => CSR_MEPC
  | .mcause   => CSR_MCAUSE
  | .mtval    => CSR_MTVAL
  | .mip      => CSR_MIP

def CsrId.all : List CsrId :=
  [ .mstatus, .misa, .mie, .mtvec, .mscratch, .mepc, .mcause, .mtval, .mip ]

def CsrId.ofAddr? (addr : BitVec 12) : Option CsrId :=
  CsrId.all.find? (fun id => id.toAddr == addr)

theorem CsrId.ofAddr?_toAddr (id : CsrId) :
    CsrId.ofAddr? id.toAddr = some id := by
  cases id <;> decide

theorem CsrId.toAddr_ofAddr? (addr : BitVec 12) (id : CsrId) (h : CsrId.ofAddr? addr = some id) :
    id.toAddr = addr :=
  eq_of_beq (List.find?_some (p := fun (id' : CsrId) => id'.toAddr == addr) h)

/-! ### Algebraic Trap & Interrupt Cause Specification (RISC-V Privileged Spec §3.1.9) -/

/-- Canonical trap causes supported by the Machine-Mode Trap Unit. -/
inductive TrapCause where
  | machExtIrq    -- 0x8000000B (Machine External Interrupt, bit 11)
  | machSwIrq     -- 0x80000003 (Machine Software Interrupt, bit 3)
  | machTimerIrq  -- 0x80000007 (Machine Timer Interrupt, bit 7)
  | ecallM        -- 0x0000000B (Environment call from M-mode)
  | breakpoint    -- 0x00000003 (Breakpoint / EBREAK)
  deriving Repr, BEq, DecidableEq

def TrapCause.toWord : TrapCause → BitVec 32
  | .machExtIrq   => 0x8000000B#32
  | .machSwIrq    => 0x80000003#32
  | .machTimerIrq => 0x80000007#32
  | .ecallM       => 0x0000000B#32
  | .breakpoint   => 0x00000003#32

def TrapCause.isInterrupt : TrapCause → Bool
  | .machExtIrq | .machSwIrq | .machTimerIrq => true
  | .ecallM | .breakpoint                    => false

/-- The MSB (bit 31) of `mcause` is 1 iff the trap was caused by an asynchronous interrupt. -/
theorem TrapCause.toWord_msb_eq_isInterrupt (c : TrapCause) :
    c.toWord.msb = c.isInterrupt := by
  cases c <;> decide

/-! ### CSR Architectural State & Interrupt Masking / Priority Semantics -/

structure CsrState where
  mstatus  : BitVec 32 := 0#32
  mie      : BitVec 32 := 0#32
  mtvec    : BitVec 32 := 0#32
  mscratch : BitVec 32 := 0#32
  mepc     : BitVec 32 := 0#32
  mcause   : BitVec 32 := 0#32
  mtval    : BitVec 32 := 0#32
  deriving Repr, BEq, DecidableEq

/-- Construct the read-only `mip` CSR value from external interrupt lines (`MTIP=7`, `MEIP=11`, `MSIP=3`). -/
def buildMip (timerIrq extIrq swIrq : Bool) : BitVec 32 :=
  let b7  : BitVec 32 := if timerIrq then (1#32 <<< 7) else 0#32
  let b11 : BitVec 32 := if extIrq   then (1#32 <<< 11) else 0#32
  let b3  : BitVec 32 := if swIrq    then (1#32 <<< 3) else 0#32
  b7 ||| b11 ||| b3

/-- Bitwise mask of interrupts that are BOTH enabled in `mie` AND pending in `mip`. -/
def enabledPending (csrs : CsrState) (timerIrq extIrq swIrq : Bool) : BitVec 32 :=
  csrs.mie &&& buildMip timerIrq extIrq swIrq

/-- Select the highest-priority enabled-and-pending asynchronous interrupt per RISC-V
    Privileged Spec §3.1.9 (`MEI (11) > MSI (3) > MTI (7)`) when global `mstatus.MIE` (bit 3) is set. -/
def pendingIrqCause? (csrs : CsrState) (timerIrq extIrq swIrq : Bool) : Option TrapCause :=
  if !csrs.mstatus.getLsbD 3 then
    none
  else if (enabledPending csrs timerIrq extIrq swIrq).getLsbD 11 then
    some .machExtIrq
  else if (enabledPending csrs timerIrq extIrq swIrq).getLsbD 3 then
    some .machSwIrq
  else if (enabledPending csrs timerIrq extIrq swIrq).getLsbD 7 then
    some .machTimerIrq
  else
    none

/-- An asynchronous interrupt is pending iff `pendingIrqCause?` returns `some cause`. -/
def isIrqPending (csrs : CsrState) (timerIrq extIrq swIrq : Bool) : Bool :=
  (pendingIrqCause? csrs timerIrq extIrq swIrq).isSome

/-- Select the 32-bit `mcause` word for a pending asynchronous interrupt. -/
def selectIrqCause (csrs : CsrState) (timerIrq extIrq swIrq : Bool) : BitVec 32 :=
  match pendingIrqCause? csrs timerIrq extIrq swIrq with
  | some c => c.toWord
  | none   => 0#32

/-- Combinational CSR read multiplexer (`rtl/rv32i/rv32i_csrs.vhd`). -/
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

/-- Update a writable Machine-Mode CSR at `addr` with `wval` (ignoring read-only and unmapped CSRs). -/
def writeCsr (csrs : CsrState) (addr : BitVec 12) (wval : BitVec 32) : CsrState :=
  if addr == CSR_MSTATUS then { csrs with mstatus := wval }
  else if addr == CSR_MIE then { csrs with mie := wval }
  else if addr == CSR_MTVEC then { csrs with mtvec := wval }
  else if addr == CSR_MSCRATCH then { csrs with mscratch := wval }
  else if addr == CSR_MEPC then { csrs with mepc := wval &&& 0xFFFFFFFC#32 }
  else if addr == CSR_MCAUSE then { csrs with mcause := wval }
  else if addr == CSR_MTVAL then { csrs with mtval := wval }
  else csrs

private def setBit32 (v : BitVec 32) (idx : Nat) (b : Bool) : BitVec 32 :=
  let mask : BitVec 32 := 1#32 <<< idx
  if b then v ||| mask else v &&& (~~~mask)

/-- Synchronous next-state transition of the Machine-Mode CSR and Trap Unit (`rtl/rv32i/rv32i_csrs.vhd`). -/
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
      mepc    := trapPc &&& 0xFFFFFFFC#32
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
    writeCsr csrs addr wval
  else
    csrs

/-! ### CSR & Trap Unit Invariant Theorems -/

/-- Reset clears all writable CSRs to zero. -/
theorem stepCsrs_reset (csrs : CsrState)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (te : Bool) (cause pc val : BitVec 32) (tr t e s : Bool) :
    stepCsrs csrs true addr wdata op te cause pc val tr t e s = {} := rfl

/-- `misa` is strictly read-only and always reads as RV32I (`0x40000100`). -/
theorem csr_misa_readonly (csrs : CsrState) (t e s : Bool) :
    readCsr csrs CSR_MISA t e s = MISA_VALUE := by
  simp [readCsr, CSR_MSTATUS, CSR_MISA]

/-- Attempting to write `misa` via any CSR instruction leaves `CsrState` completely unchanged. -/
theorem stepCsrs_write_misa_noop (csrs : CsrState) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (t e s : Bool) :
    stepCsrs csrs false CSR_MISA wdata op false cause pc val false t e s = csrs := by
  simp [stepCsrs, writeCsr, CSR_MISA, CSR_MSTATUS, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH,
        CSR_MEPC, CSR_MCAUSE, CSR_MTVAL]

/-- `mip` reflects the external interrupt lines `(timerIrq, extIrq, swIrq)` and is read-only to CSR instructions. -/
theorem csr_mip_readonly (csrs : CsrState) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (t e s : Bool) :
    readCsr csrs CSR_MIP t e s = buildMip t e s ∧
    stepCsrs csrs false CSR_MIP wdata op false cause pc val false t e s = csrs := by
  constructor
  · simp [readCsr, CSR_MIP, CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC,
          CSR_MSCRATCH, CSR_MEPC, CSR_MCAUSE, CSR_MTVAL]
  · simp [stepCsrs, writeCsr, CSR_MIP, CSR_MSTATUS, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH,
          CSR_MEPC, CSR_MCAUSE, CSR_MTVAL]

/-- Writing back `readCsr csrs addr t e s` into `addr` via `writeCsr` is always the identity on `CsrState`
    when `mepc` satisfies the `IALIGN=32` alignment invariant (`mepc[1:0] = 0`). -/
theorem writeCsr_readCsr_id (csrs : CsrState) (addr : BitVec 12) (t e s : Bool)
    (hmepc : csrs.mepc &&& 0xFFFFFFFC#32 = csrs.mepc) :
    writeCsr csrs addr (readCsr csrs addr t e s) = csrs := by
  cases csrs
  by_cases h1 : addr == CSR_MSTATUS
  · have heq := eq_of_beq h1; subst heq; rfl
  · by_cases h2 : addr == CSR_MIE
    · have heq := eq_of_beq h2; subst heq; rfl
    · by_cases h3 : addr == CSR_MTVEC
      · have heq := eq_of_beq h3; subst heq; rfl
      · by_cases h4 : addr == CSR_MSCRATCH
        · have heq := eq_of_beq h4; subst heq; rfl
        · by_cases h5 : addr == CSR_MEPC
          · have heq := eq_of_beq h5; subst heq
            simp [writeCsr, readCsr, CSR_MEPC, CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH, hmepc]
          · by_cases h6 : addr == CSR_MCAUSE
            · have heq := eq_of_beq h6; subst heq; rfl
            · by_cases h7 : addr == CSR_MTVAL
              · have heq := eq_of_beq h7; subst heq; rfl
              · simp [writeCsr, h1, h2, h3, h4, h5, h6, h7]

/-- Executing `CSRRS`/`CSRRSI`/`CSRRC`/`CSRRCI` with `wdata = 0#32` (`rs1 = x0` or `uimm = 0`)
    is a pure state no-op across all CSR addresses (given `IALIGN=32` aligned `mepc`). -/
theorem stepCsrs_set_clear_zero_noop (csrs : CsrState) (addr : BitVec 12) (op : BitVec 3)
    (cause pc val : BitVec 32) (t e s : Bool)
    (hmepc : csrs.mepc &&& 0xFFFFFFFC#32 = csrs.mepc)
    (hop : op = FUNCT3_CSRRS ∨ op = FUNCT3_CSRRSI ∨ op = FUNCT3_CSRRC ∨ op = FUNCT3_CSRRCI) :
    stepCsrs csrs false addr 0#32 op false cause pc val false t e s = csrs := by
  have hor0 : ∀ x : BitVec 32, (x ||| 0#32) = x := by intro x; bv_decide
  have hand0 : ∀ x : BitVec 32, (x &&& 0xFFFFFFFF#32) = x := by intro x; bv_decide
  rcases hop with rfl | rfl | rfl | rfl <;>
    simp [stepCsrs, FUNCT3_CSRRS, FUNCT3_CSRRSI, FUNCT3_CSRRC, FUNCT3_CSRRCI,
          FUNCT3_CSRRW, FUNCT3_CSRRWI, hor0, hand0, writeCsr_readCsr_id _ _ _ _ _ hmepc]

/-- Trap entry saves 4-byte-aligned `trapPc` into `mepc`, records `mcause` and `mtval`, disables global `MIE` (bit 3),
    copies previous `MIE` into `MPIE` (bit 7), and preserves `mie`, `mtvec`, and `mscratch`. -/
theorem trap_entry_updates_mstatus_and_mepc (csrs : CsrState)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (ret t e s : Bool) :
    let next := stepCsrs csrs false addr wdata op true cause pc val ret t e s
    next.mepc = (pc &&& 0xFFFFFFFC#32) ∧
    next.mcause = cause ∧
    next.mtval = val ∧
    next.mstatus.getLsbD 3 = false ∧
    next.mstatus.getLsbD 7 = csrs.mstatus.getLsbD 3 ∧
    next.mie = csrs.mie ∧
    next.mtvec = csrs.mtvec ∧
    next.mscratch = csrs.mscratch := by
  simp only [stepCsrs, setBit32, Bool.false_eq_true, ↓reduceIte]
  refine ⟨trivial, trivial, trivial, ?_, ?_, trivial, trivial, trivial⟩ <;> bv_decide

/-- `MRET` restores `MIE` (bit 3) from `MPIE` (bit 7), sets `MPIE` to 1,
    and preserves all other CSR registers (`mepc`, `mcause`, `mtval`, `mie`, `mtvec`, `mscratch`). -/
theorem mret_restores_mie (csrs : CsrState)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (cause pc val : BitVec 32) (t e s : Bool) :
    let next := stepCsrs csrs false addr wdata op false cause pc val true t e s
    next.mstatus.getLsbD 3 = csrs.mstatus.getLsbD 7 ∧
    next.mstatus.getLsbD 7 = true ∧
    next.mepc = csrs.mepc ∧
    next.mcause = csrs.mcause ∧
    next.mtval = csrs.mtval ∧
    next.mie = csrs.mie ∧
    next.mtvec = csrs.mtvec ∧
    next.mscratch = csrs.mscratch := by
  simp only [stepCsrs, setBit32, Bool.false_eq_true, ↓reduceIte]
  refine ⟨?_, ?_, trivial, trivial, trivial, trivial, trivial, trivial⟩ <;> bv_decide

/-- `isIrqPending` is equivalent to `mstatus.MIE` being enabled and at least one of
    `MEI (11)`, `MSI (3)`, or `MTI (7)` being both enabled in `mie` and pending in `mip`. -/
theorem isIrqPending_iff (csrs : CsrState) (t e s : Bool) :
    isIrqPending csrs t e s =
      (csrs.mstatus.getLsbD 3 &&
       ((csrs.mie.getLsbD 11 && e) || (csrs.mie.getLsbD 3 && s) || (csrs.mie.getLsbD 7 && t))) := by
  have h11 : (enabledPending csrs t e s).getLsbD 11 = (csrs.mie.getLsbD 11 && e) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  have h3 : (enabledPending csrs t e s).getLsbD 3 = (csrs.mie.getLsbD 3 && s) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  have h7 : (enabledPending csrs t e s).getLsbD 7 = (csrs.mie.getLsbD 7 && t) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  unfold isIrqPending pendingIrqCause?
  rw [h11, h3, h7]
  cases csrs.mstatus.getLsbD 3 <;>
    cases (csrs.mie.getLsbD 11 && e) <;>
    cases (csrs.mie.getLsbD 3 && s) <;>
    cases (csrs.mie.getLsbD 7 && t) <;> rfl

/-- `IALIGN = 32` alignment invariant on `mepc` (`mepc[1:0] = 0`). -/
def mepcAligned (csrs : CsrState) : Prop :=
  csrs.mepc &&& 0xFFFFFFFC#32 = csrs.mepc

/-- The reset/default `CsrState` satisfies `mepcAligned`. -/
theorem mepcAligned_default : mepcAligned {} := by
  unfold mepcAligned; decide

private theorem bv_and_mask_idem (x : BitVec 32) :
    (x &&& 0xFFFFFFFC#32) &&& 0xFFFFFFFC#32 = x &&& 0xFFFFFFFC#32 := by
  bv_decide

/-- `writeCsr` preserves `mepcAligned` across all CSR addresses and write values. -/
theorem writeCsr_preserves_mepcAligned (csrs : CsrState) (addr : BitVec 12) (wval : BitVec 32)
    (h : mepcAligned csrs) :
    mepcAligned (writeCsr csrs addr wval) := by
  unfold mepcAligned writeCsr
  split
  · exact h
  · split
    · exact h
    · split
      · exact h
      · split
        · exact h
        · split
          · exact bv_and_mask_idem wval
          · split
            · exact h
            · split
              · exact h
              · exact h

/-- `stepCsrs` preserves `mepcAligned` across reset, traps, `MRET`, and CSR writes. -/
theorem stepCsrs_preserves_mepcAligned (csrs : CsrState) (reset : Bool)
    (addr : BitVec 12) (wdata : BitVec 32) (op : BitVec 3)
    (te : Bool) (cause pc val : BitVec 32) (tr t e s : Bool)
    (h : mepcAligned csrs) :
    mepcAligned (stepCsrs csrs reset addr wdata op te cause pc val tr t e s) := by
  unfold stepCsrs
  split
  · exact mepcAligned_default
  · split
    · exact bv_and_mask_idem pc
    · split
      · exact h
      · split
        · exact writeCsr_preserves_mepcAligned csrs addr _ h
        · exact h

/-- Interrupt Mask & Priority Soundness Theorem:
    Any cause returned by `pendingIrqCause?` is guaranteed to be enabled in `mie`, asserted on its
    input line, and strictly higher priority (`MEI > MSI > MTI`) than any other enabled pending IRQ.
    In particular, a disabled interrupt (`mie[bit] = false`) can never be selected as `mcause`. -/
theorem pendingIrqCause?_masked_and_prioritized (csrs : CsrState) (t e s : Bool) :
    (pendingIrqCause? csrs t e s = some .machExtIrq ↔
      (csrs.mstatus.getLsbD 3 = true ∧ csrs.mie.getLsbD 11 = true ∧ e = true)) ∧
    (pendingIrqCause? csrs t e s = some .machSwIrq ↔
      (csrs.mstatus.getLsbD 3 = true ∧ ¬(csrs.mie.getLsbD 11 = true ∧ e = true) ∧
       csrs.mie.getLsbD 3 = true ∧ s = true)) ∧
    (pendingIrqCause? csrs t e s = some .machTimerIrq ↔
      (csrs.mstatus.getLsbD 3 = true ∧ ¬(csrs.mie.getLsbD 11 = true ∧ e = true) ∧
       ¬(csrs.mie.getLsbD 3 = true ∧ s = true) ∧ csrs.mie.getLsbD 7 = true ∧ t = true)) := by
  have h11 : (enabledPending csrs t e s).getLsbD 11 = (csrs.mie.getLsbD 11 && e) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  have h3 : (enabledPending csrs t e s).getLsbD 3 = (csrs.mie.getLsbD 3 && s) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  have h7 : (enabledPending csrs t e s).getLsbD 7 = (csrs.mie.getLsbD 7 && t) := by
    cases t <;> cases e <;> cases s <;> (simp only [enabledPending, buildMip]; bv_decide)
  unfold pendingIrqCause?
  rw [h11, h3, h7]
  cases csrs.mstatus.getLsbD 3 <;>
    cases csrs.mie.getLsbD 11 <;> cases e <;>
    cases csrs.mie.getLsbD 3 <;> cases s <;>
    cases csrs.mie.getLsbD 7 <;> cases t <;> decide

end HackCpuFormal.Rv32i
