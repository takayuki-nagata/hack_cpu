import HackCpuFormal.Hack.Types
import HackCpuFormal.Hack.Decode
import HackCpuFormal.Hack.Alu
import HackCpuFormal.Hack.Cpu
import HackCpuFormal.Rv32i.Types
import HackCpuFormal.Rv32i.Cpu
import HackCpuFormal.Unified.ModeDetector

namespace HackCpuFormal.Unified

open HackCpuFormal.Rv32i
open HackCpuFormal.Hack

structure UnifiedState where
  modeDet : ModeDetState := {}
  rv      : Rv32iState   := {}
  deriving Repr, BEq

structure UnifiedInput where
  instr    : BitVec 32
  dataIn   : BitVec 32
  reset    : Bool
  timerIrq : Bool := false
  extIrq   : Bool := false
  swIrq    : Bool := false
  deriving Repr, BEq, DecidableEq

structure UnifiedOutput where
  pcOut      : BitVec 32
  dataAddr   : BitVec 32
  dataOut    : BitVec 32
  memWrite   : Bool
  activeMode : Bool  -- false: Hack 16-bit, true: RISC-V 32-bit
  deriving Repr, BEq, DecidableEq

/-- Helper: execute Hack 16-bit combinational semantics using x1=A, x2=D. -/
def evalHackMode (regs : Array (BitVec 32)) (pc : BitVec 32)
    (instr16 : BitVec 16) (dataIn : BitVec 32) :
    BitVec 32 × BitVec 32 × Bool × BitVec 32 × BitVec 32 × BitVec 32 :=
  let dec := Hack.decode instr16
  let regA := readReg regs 1#5
  let regD := readReg regs 2#5
  let a16 := regA.truncate 16
  let d16 := regD.truncate 16
  let m16 := dataIn.truncate 16
  let y16 := if dec.a then m16 else a16
  let aluRes := Hack.alu d16 y16 (Hack.AluCtrl.ofBitVec dec.c)
  let out32 : BitVec 32 :=
    if !dec.i then (0#1 ++ dec.v).zeroExtend 32
    else aluRes.out.signExtend 32
  let aNext : BitVec 32 :=
    if !dec.i then out32
    else if dec.d.getLsbD 2 then out32
    else regA
  let dNext : BitVec 32 :=
    if dec.i && dec.d.getLsbD 1 then out32 else regD
  let jump := dec.i && Hack.shouldJump dec.j aluRes.zr aluRes.ng
  let pcNext := if jump then regA else pc + 2#32
  let writeM := dec.i && dec.d.getLsbD 0
  (regA, out32, writeM, aNext, dNext, pcNext)

/-- Architectural specification of `unified_cpu` combinational outputs. -/
def evalComb (s : UnifiedState) (inp : UnifiedInput) : UnifiedOutput :=
  let isRiscv := evalModeDet s.modeDet inp.instr
  if isRiscv then
    let rvOut := Rv32i.evalComb s.rv
      { instr := inp.instr, dataIn := inp.dataIn, reset := inp.reset,
        timerIrq := inp.timerIrq, extIrq := inp.extIrq, swIrq := inp.swIrq }
    { pcOut      := rvOut.pcOut
      dataAddr   := rvOut.dataAddr
      dataOut    := rvOut.dataOut
      memWrite   := rvOut.memWrite
      activeMode := true }
  else
    let (dataAddr, dataOut, writeM, _, _, _) :=
      evalHackMode s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn
    { pcOut      := s.rv.pc
      dataAddr   := dataAddr
      dataOut    := dataOut
      memWrite   := writeM
      activeMode := false }

/-- Architectural specification of `unified_cpu` synchronous next-state transition. -/
def step (s : UnifiedState) (inp : UnifiedInput) : UnifiedState :=
  let nextMode := stepModeDet s.modeDet inp.reset inp.instr
  if inp.reset then
    { modeDet := nextMode, rv := {} }
  else
    let isRiscv := evalModeDet s.modeDet inp.instr
    if isRiscv then
      let nextRv := Rv32i.step s.rv
        { instr := inp.instr, dataIn := inp.dataIn, reset := false,
          timerIrq := inp.timerIrq, extIrq := inp.extIrq, swIrq := inp.swIrq }
      { modeDet := nextMode, rv := nextRv }
    else
      let (_, _, _, aNext, dNext, pcNext) :=
        evalHackMode s.rv.regs s.rv.pc (inp.instr.truncate 16) inp.dataIn
      let regs1 := writeReg s.rv.regs 1#5 aNext
      let regs2 := writeReg regs1 2#5 dNext
      { modeDet := nextMode, rv := { s.rv with pc := pcNext, regs := regs2 } }

end HackCpuFormal.Unified
