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

-- Verify that every theorem/definition identifier referenced in README.md exists in the Lean environment.
private def readmeIdentifiers : List Name := [
  `HackCpuFormal.Hack.alu_comp_correct,
  `HackCpuFormal.Hack.alu_flags_trichotomy,
  `HackCpuFormal.Hack.Instr.decode?_encode,
  `HackCpuFormal.Hack.RomFits15Bit,
  `HackCpuFormal.Hack.fetchRom_eq_pin_when_in_15bit,
  `HackCpuFormal.Rv32i.rv32iAlu_unused_zero,
  `HackCpuFormal.Rv32i.evalBranch_spec,
  `HackCpuFormal.Rv32i.store_load_roundtrip_sb,
  `HackCpuFormal.Rv32i.store_load_roundtrip_sh,
  `HackCpuFormal.Rv32i.store_load_roundtrip_sw,
  `HackCpuFormal.Rv32i.RegFile.read_zero,
  `HackCpuFormal.Rv32i.RegFile.write_zero,
  `HackCpuFormal.Rv32i.RegFile.read_write_self,
  `HackCpuFormal.Rv32i.RegFile.read_write_ne,
  `HackCpuFormal.Rv32i.writeCsr_readCsr_id,
  `HackCpuFormal.Rv32i.stepCsrs_set_clear_zero_noop,
  `HackCpuFormal.Rv32i.pendingIrqCause?_masked_and_prioritized,
  `HackCpuFormal.Rv32i.irq_preempts_without_side_effects,
  `HackCpuFormal.Rv32i.step_jalr_same_rd_rs1,
  `HackCpuFormal.Rv32i.step_csrrw_atomic_swap_mscratch,
  `HackCpuFormal.Unified.translateHack_comp_sound,
  `HackCpuFormal.Unified.translateHack_standard_c_sound,
  `HackCpuFormal.Unified.unified_rv32i_step_bisim,
  `HackCpuFormal.Unified.unified_runs_rv32i_rom_identically,
  `HackCpuFormal.Unified.unified_hack_step_bisim,
  `HackCpuFormal.Unified.unified_runs_hack_rom_identically,
  `HackCpuFormal.Unified.projHackState,
  `HackCpuFormal.Unified.HackPcAligned,
  `HackCpuFormal.Unified.isHackEntryWord,
  `HackCpuFormal.Unified.rv32i_instr_boots_rv32i,
  `HackCpuFormal.Unified.hack_crt0_16384_boots_hack,
  `HackCpuFormal.Unified.modeDet_multi_step_persistence,
  `HackCpuFormal.Unified.unified_hack_mode_isolation,
  `HackCpuFormal.Unified.hackWordToByteAddr,
  `HackCpuFormal.Unified.projectHackRamFromUnifiedMem,
  `HackCpuFormal.Unified.projectHackRam_write_eq,
  `HackCpuFormal.Unified.unified_reset_state_erasure
]

#eval show CoreM Unit from do
  let env ← getEnv
  let missing := readmeIdentifiers.filter fun n => !env.contains n
  if !missing.isEmpty then
    let msg := String.intercalate "\n  " (missing.map toString)
    throwError s!"README identifier check FAILED ({missing.length} missing):\n  {msg}"
  IO.println s!"[audit-readme] OK: all {readmeIdentifiers.length} identifiers documented in README.md exist."

end HackCpuFormal.Audit
