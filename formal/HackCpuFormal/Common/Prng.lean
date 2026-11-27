namespace HackCpuFormal.Common

/-- Deterministic xorshift32 PRNG for reproducible test vector generation. -/
structure Prng where
  state : UInt32
  deriving Repr, BEq

def Prng.init (seed : UInt32 := 0x12345678) : Prng :=
  ⟨if seed == 0 then 0x12345678 else seed⟩

def Prng.next32 (g : Prng) : UInt32 × Prng :=
  let x := g.state
  let x := x ^^^ (x <<< 13)
  let x := x ^^^ (x >>> 17)
  let x := x ^^^ (x <<< 5)
  let x := if x == 0 then 0x9E3779B9 else x
  (x, ⟨x⟩)

def Prng.nextBv32 (g : Prng) : BitVec 32 × Prng :=
  let (v, g') := g.next32
  (BitVec.ofNat 32 v.toNat, g')

def Prng.nextBv16 (g : Prng) : BitVec 16 × Prng :=
  let (v, g') := g.next32
  (BitVec.ofNat 16 (v.toNat &&& 0xFFFF), g')

def Prng.nextBool (g : Prng) : Bool × Prng :=
  let (v, g') := g.next32
  ((v &&& 1) == 1, g')

def Prng.nextNat (g : Prng) (bound : Nat) : Nat × Prng :=
  if bound == 0 then (0, g)
  else
    let (v, g') := g.next32
    (v.toNat % bound, g')

/-- Representative 16-bit boundary and bit-pattern values. -/
def boundary16 : List (BitVec 16) :=
  [ 0x0000#16, 0x0001#16, 0x0002#16,
    0x7FFE#16, 0x7FFF#16, 0x8000#16, 0x8001#16,
    0xFFFE#16, 0xFFFF#16, 0x5555#16, 0xAAAA#16 ]

/-- Representative 32-bit boundary and bit-pattern values. -/
def boundary32 : List (BitVec 32) :=
  [ 0x00000000#32, 0x00000001#32, 0x00000002#32,
    0x0000001F#32, 0x00000020#32,
    0x7FFFFFFE#32, 0x7FFFFFFF#32, 0x80000000#32, 0x80000001#32,
    0xFFFFFFFE#32, 0xFFFFFFFF#32,
    0x55555555#32, 0xAAAAAAAA#32, 0x12345678#32, 0x89ABCDEF#32 ]

private def hexDigit (n : Nat) : Char :=
  match n % 16 with
  | 0  => '0' | 1  => '1' | 2  => '2' | 3  => '3'
  | 4  => '4' | 5  => '5' | 6  => '6' | 7  => '7'
  | 8  => '8' | 9  => '9' | 10 => 'A' | 11 => 'B'
  | 12 => 'C' | 13 => 'D' | 14 => 'E' | _  => 'F'

/-- Format a BitVec of width `n` (multiple of 4) as fixed-width uppercase hex. -/
def bvToHex {n : Nat} (v : BitVec n) : String :=
  let digits := (n + 3) / 4
  let rec go (k : Nat) (acc : List Char) : List Char :=
    match k with
    | 0 => acc
    | k' + 1 =>
      let shift := (digits - 1 - k') * 4
      let nib := (v.toNat >>> shift) &&& 0xF
      go k' (hexDigit nib :: acc)
  String.ofList (go digits []).reverse

/-- Format a BitVec of arbitrary width `n` as fixed-width binary string (MSB first). -/
def bvToBin {n : Nat} (v : BitVec n) : String :=
  let rec go (k : Nat) (acc : List Char) : List Char :=
    match k with
    | 0 => acc
    | k' + 1 =>
      let bit := if ((v.toNat >>> k') &&& 1) == 1 then '1' else '0'
      go k' (bit :: acc)
  String.ofList (go n []).reverse

def boolToBit (b : Bool) : String :=
  if b then "1" else "0"

end HackCpuFormal.Common
