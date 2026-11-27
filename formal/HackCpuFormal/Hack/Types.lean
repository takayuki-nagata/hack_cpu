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
def AluCtrl.ofBitVec (c : BitVec 6) : AluCtrl :=
  { zx := c.getLsbD 5
    nx := c.getLsbD 4
    zy := c.getLsbD 3
    ny := c.getLsbD 2
    f  := c.getLsbD 1
    no := c.getLsbD 0 }

structure AluOutput where
  out : BitVec 16
  zr  : Bool
  ng  : Bool
  deriving Repr, BEq, DecidableEq

/-- Decoded Hack instruction fields matching `rtl/hack/decode.vhd`. -/
structure DecodedInstr where
  i : Bool
  v : BitVec 15
  a : Bool
  c : BitVec 6   -- MSB=c(0)=zx ... LSB=c(5)=no
  d : BitVec 3   -- MSB=d(0)=A, bit1=d(1)=D, LSB=d(2)=M
  j : BitVec 3   -- MSB=j(0)=<0, bit1=j(1)==0, LSB=j(2)=>0
  deriving Repr, BEq, DecidableEq

/-- Architectural state of the standalone 16-bit Hack CPU (`rtl/hack/cpu.vhd`). -/
structure HackState where
  aReg  : BitVec 16 := 0#16
  dReg  : BitVec 16 := 0#16
  pcReg : BitVec 16 := 0#16
  deriving Repr, BEq, DecidableEq

/-- Cycle inputs to `rtl/hack/cpu.vhd`. -/
structure HackInput where
  inM         : BitVec 16
  instruction : BitVec 16
  reset       : Bool
  deriving Repr, BEq, DecidableEq

/-- Cycle combinational outputs of `rtl/hack/cpu.vhd`. -/
structure HackOutput where
  outM     : BitVec 16
  writeM   : Bool
  addressM : BitVec 15
  pc       : BitVec 15
  deriving Repr, BEq, DecidableEq

end HackCpuFormal.Hack
