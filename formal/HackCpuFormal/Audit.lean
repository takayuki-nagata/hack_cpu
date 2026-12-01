import Lean
import HackCpuFormal
import HackCpuFormal.Main

open Lean

namespace HackCpuFormal.Audit

private def isProjectModule (m : Name) : Bool :=
  m == `HackCpuFormal || m.getRoot == `HackCpuFormal

private def isProjectDecl (env : Environment) (name : Name) : Bool :=
  match env.getModuleIdxFor? name with
  | some idx =>
    match env.header.moduleNames[idx.toNat]? with
    | some modName => isProjectModule modName
    | none => false
  | none =>
    -- Declaration defined in the current module (`HackCpuFormal.Audit`)
    true

/--
A `bv_decide` native axiom is only allowed if:
1. Its name has the shape `<parent>._native.bv_decide.ax_<suffix>` where `<parent>`
   is an existing declaration in the environment, AND
2. Its type is an equality `Std.Tactic.BVDecide.Reflect.verifyBVExpr _ _ = true`
   (closing spoofed axioms such as `axiom HackCpuFormal.x._native.bv_decide.ax_1 : False`).
-/
private def isBvDecideAxiom (env : Environment) (ax : Name) : Bool :=
  let parts := ax.toString.splitOn "._native.bv_decide.ax_"
  if parts.length != 2 then
    false
  else
    let parentStr := parts[0]!
    let parentExists := env.contains parentStr.toName
    let validType :=
      match env.find? ax with
      | some (.axiomInfo val) =>
        match val.type with
        | .app (.app (.app (.const ``Eq _) (.const ``Bool _)) lhs) (.const ``Bool.true _) =>
          lhs.isAppOf ``Std.Tactic.BVDecide.Reflect.verifyBVExpr
        | _ => false
      | _ => false
    parentExists && validType

private def isAllowedAxiom (env : Environment) (ax : Name) : Bool :=
  ax == ``propext ||
  ax == ``Classical.choice ||
  ax == ``Quot.sound ||
  isBvDecideAxiom env ax

-- Compile-time axiom and `sorry` audit over every declaration defined in any
-- `HackCpuFormal` module (including `HackCpuFormal.Main`, private declarations,
-- and declarations outside the `HackCpuFormal` namespace).
#eval show CoreM Unit from do
  let env ← getEnv
  let mut violations : Array String := #[]
  let mut stdOnlyCount : Nat := 0
  let mut bvDecideCount : Nat := 0
  let names : Array Name := env.constants.fold (init := #[]) fun acc name _ =>
    if isProjectDecl env name then
      acc.push name
    else
      acc
  for name in names do
    let axioms ← Lean.collectAxioms name
    let mut usesBvDecide := false
    for ax in axioms do
      if !isAllowedAxiom env ax then
        violations := violations.push s!"{name} depends on disallowed axiom: {ax}"
      else if isBvDecideAxiom env ax then
        usesBvDecide := true
    if usesBvDecide then
      bvDecideCount := bvDecideCount + 1
    else
      stdOnlyCount := stdOnlyCount + 1
  if !violations.isEmpty then
    let preview := violations.toList.take 20
    let msg := String.intercalate "\n  " preview
    throwError s!"Axiom audit FAILED ({violations.size} violation(s)):\n  {msg}"
  IO.println s!"[audit-axioms] OK: {stdOnlyCount} decls (std axioms only), {bvDecideCount} decls (+bv_decide native), 0 sorryAx, 0 disallowed axioms."

private def extractBackticks (s : String) : List String :=
  let parts := s.splitOn "`"
  let rec go (xs : List String) (isInside : Bool) (acc : List String) : List String :=
    match xs with
    | [] => acc.reverse
    | x :: rest =>
      if isInside then
        go rest false (x :: acc)
      else
        go rest true acc
  go parts false []

private def resolveLeanIdent (env : Environment) (tok : String) : Option Name :=
  let candidates : List String := [
    tok,
    s!"HackCpuFormal.{tok}",
    s!"HackCpuFormal.Hack.{tok}",
    s!"HackCpuFormal.Rv32i.{tok}",
    s!"HackCpuFormal.Rv32i.RegFile.{tok}",
    s!"HackCpuFormal.Unified.{tok}"
  ]
  candidates.findSome? fun s =>
    let n := s.toName
    if env.contains n then some n else none

private def isIdentChar (c : Char) : Bool :=
  c.isAlphanum || c == '_' || c == '.' || c == '?'

private def looksLikeLeanIdent (tok : String) : Bool :=
  if tok.isEmpty then false
  else if tok.any (fun c => !isIdentChar c) then false
  else if tok.startsWith "." || tok.endsWith "." then false
  else if tok.startsWith "0x" || tok.startsWith "0b" then false
  else if tok.endsWith ".vhd" || tok.endsWith ".lean" || tok.endsWith ".vec" ||
          tok.endsWith ".py" || tok.endsWith ".md" || tok.endsWith ".toml" then false
  else if tok.all (fun c => c.isDigit) then false
  else true

-- Non-Lean hardware/ISA/tooling terms that legitimately appear in backticks
-- inside the formal specification sections of README.md.
private def nonLeanTerms : List String := [
  "A", "D", "PC", "pc", "x0", "x1", "x2", "x3..x31", "a15", "w16", "rd", "rs1",
  "zr", "ng", "comp", "writeM", "memWrite", "mem_wstrb", "data_addr", "reset",
  "false", "true", "none", "wdata", "wstrb", "pcReg", "pcReg.toNat", "rom.length",
  "rv.pc", "hack_pc", "wordIndex",
  "ROM", "RAM", "Zicsr", "funct3", "funct7", "MIE", "MPIE", "MODE", "MPP", "WARL",
  "IALIGN", "mstatus", "mstatus.MIE", "mepc", "mcause", "misa", "mip", "mie",
  "mtvec", "mscratch", "mtval",
  "MRET", "ECALL", "EBREAK", "CSRRS", "CSRRC", "CSRRW", "JALR", "SW", "MUL",
  "JGT", "JEQ", "JGE", "JLT", "JNE", "JLE", "JMP", "ALU_ADD",
  "BitVec", "bv_decide", "sorry", "sorryAx", "propext", "Classical.choice", "Quot.sound",
  "Std.Tactic.BVDecide", "Lean.collectAxioms", "m2h", "crt0", "has",
  "unified_cpu", "unified_cpu_diff_tb", "encR", "encFence",
  "hack_cpu", "hack_tools", "HackCpuFormal", "Hack", "Rv32i", "Unified", "csrs"
]

private def sliceBetween (content startMarker endMarker : String) : String :=
  match content.splitOn startMarker with
  | _ :: afterStart :: _ =>
    match afterStart.splitOn endMarker with
    | body :: _ => body
    | [] => ""
  | _ => ""

-- Dynamically parse `../README.md` and verify that every Lean identifier
-- referenced in the formal specification sections exists in the Lean environment.
#eval show CoreM Unit from do
  let env ← getEnv
  let readmePath : System.FilePath := "../README.md"
  let content ← IO.FS.readFile readmePath
  let section1 := sliceBetween content "#### Unified Hack-Mode Addressing" "### 2. Standalone 16-Bit Hack CPU Core"
  let section2 := sliceBetween content "## Formal Specification & Verification with Lean 4" "### 3. Boundary with VHDL Implementation"
  let combined := section1 ++ "\n" ++ section2
  if combined.trimAscii.isEmpty then
    throwError "README identifier check FAILED: could not locate formal specification sections in ../README.md"
  let tokens := (extractBackticks combined).filter looksLikeLeanIdent
  let mut matched : Array Name := #[]
  let mut unknown : Array String := #[]
  for tok in tokens do
    if nonLeanTerms.contains tok then
      continue
    match resolveLeanIdent env tok with
    | some n =>
      if !matched.contains n then
        matched := matched.push n
    | none =>
      if !unknown.contains tok then
        unknown := unknown.push tok
  if !unknown.isEmpty then
    let msg := String.intercalate "\n  " unknown.toList
    throwError s!"README identifier check FAILED ({unknown.size} unresolved identifier(s) in ../README.md):\n  {msg}"
  if matched.size < 30 then
    throwError s!"README identifier check FAILED: expected >= 30 resolved Lean identifiers, found only {matched.size}"
  IO.println s!"[audit-readme] OK: all {matched.size} Lean identifiers extracted from ../README.md exist."

end HackCpuFormal.Audit
