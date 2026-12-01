import Lean
import HackCpuFormal

open Lean

namespace HackCpuFormal.Audit

private def isBvDecideAxiom (ax : Name) : Bool :=
  (ax.toString.splitOn "._native.bv_decide.ax_").length > 1

private def isAllowedAxiom (ax : Name) : Bool :=
  ax == ``propext ||
  ax == ``Classical.choice ||
  ax == ``Quot.sound ||
  isBvDecideAxiom ax

-- Compile-time axiom and `sorry` audit over every declaration in `HackCpuFormal.*`.
-- Fails the build if any declaration depends on `sorryAx` or any user-defined / non-allowlisted axiom.
#eval show CoreM Unit from do
  let env ← getEnv
  let mut violations : Array String := #[]
  let mut stdOnlyCount : Nat := 0
  let mut bvDecideCount : Nat := 0
  let names : Array Name := env.constants.fold (init := #[]) fun acc name _ =>
    if name.getRoot == `HackCpuFormal &&
       name != ``HackCpuFormal.Audit.isBvDecideAxiom &&
       name != ``HackCpuFormal.Audit.isAllowedAxiom then
      acc.push name
    else
      acc
  for name in names do
    let axioms ← Lean.collectAxioms name
    let mut usesBvDecide := false
    for ax in axioms do
      if !isAllowedAxiom ax then
        violations := violations.push s!"{name} depends on disallowed axiom: {ax}"
      else if isBvDecideAxiom ax then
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

end HackCpuFormal.Audit
