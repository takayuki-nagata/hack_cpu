# Hack & RISC-V RV32I VHDL CPU Core Implementation

A modern VHDL-2008 implementation of the **Nand2Tetris 16-bit Hack CPU**, the **32-bit RISC-V RV32I + Zicsr Processor Core**, and a **Unified Auto-Detection Micro-Op Translation CPU Core**, anchored by **Lean 4 as the Single Source of Truth for the ISA & Dual-Mode Integration Specification** (`formal/`), **Model-RTL Differential Verification** (`testbench/formal/`), and **Official RISC-V Architectural Test Compliance (`riscv-arch-test`)**.

---

## Project Structure

```
hack_cpu/
├── Makefile                        # Build, simulation & formal verification targets
├── README.md                       # Project documentation
├── LICENSE                         # MIT License
├── .gitignore                      # Git ignore rules
├── .gitmodules                     # Git Submodules configuration
├── .github/
│   └── workflows/
│       └── test.yml                # GitHub Actions Continuous Integration pipeline
├── scripts/
│   ├── link.ld                     # Bare-metal linker script for compliance test compilation
│   ├── run_arch_test.py            # Automated riscv-arch-test harness script
│   └── target_env/                 # Target headers for riscv-arch-test framework
├── vendor/
│   └── riscv-arch-test             # Official RISC-V Architectural Test Suite (Git Submodule)
├── rtl/                            # RTL Design Sources (VHDL-2008)
│   ├── hack/                       # Standalone 16-bit Hack CPU RTL (alu.vhd, decode.vhd, cpu.vhd)
│   ├── rv32i/                      # Standalone 32-bit RISC-V RV32I CPU RTL (rv32i_types.vhd, etc.)
│   └── unified/                    # Unified Micro-Op Translation CPU RTL (unified_cpu.vhd, etc.)
├── formal/                         # Lean 4 Canonical ISA Specification, Proofs & Golden Oracle
│   ├── lean-toolchain              # Pinned Lean 4 toolchain version
│   ├── lakefile.toml               # Zero-dependency Lake build configuration
│   ├── HackCpuFormal.lean          # Root formal specification library
│   └── HackCpuFormal/              # Executable formal specifications & bv_decide proofs
│       ├── Main.lean               # CLI entry point for golden vector generation (gen-vectors)
│       ├── Common/
│       │   └── Prng.lean           # Deterministic PRNG, boundary values & hex/bin formatters
│       ├── Hack/
│       │   ├── Alu.lean            # Algebraic 18-variant Comp ADT, AluCtrl & 16-bit ALU theorems
│       │   ├── Decode.lean         # Algebraic Instr/DestMask/JumpCond AST & encode/decode roundtrips
│       │   ├── Cpu.lean            # Hack CPU operational semantics & closed Hack.Machine (ROM + RAM)
│       │   └── Vectors.lean        # Golden vector oracle for hack_alu, hack_decode & hack_cpu
│       ├── Rv32i/
│       │   ├── Alu.lean            # Algebraic 12-variant AluOp ADT & 32-bit ALU theorems
│       │   ├── Decode.lean         # All 47 RV32I+Zicsr+M-Trap Instr AST & encoder/decoder roundtrips
│       │   ├── Csrs.lean           # CsrId, TrapCause, MEI>MSI>MTI masked priority & CSR/Trap transitions
│       │   ├── Cpu.lean            # Total RegFile (x0=0), 4-bit memWstrb, sub-word RAM & Rv32i.Machine
│       │   └── Vectors.lean        # Golden vector oracle for rv32i_alu, rv32i_decode, rv32i_csrs & rv32i_cpu
│       └── Unified/
│           ├── ModeDetector.lean   # ExecMode, ModeDetState, isHackEntryWord & boot-detection contract
│           ├── Cpu.lean            # HackMicroOp translator, 32-bit micro-op execution & Unified.Machine
│           ├── Refinement.lean     # Micro-op soundness, mode isolation & whole-program bisimulation proofs
│           └── Vectors.lean        # Golden vector oracle for auto_mode_detector & unified_cpu
└── testbench/                      # Testbenches
    ├── hack/                       # Hack 16-bit Testbenches
    ├── rv32i/                      # RV32I Testbenches & Compliance Test Suite
    ├── unified/                    # Unified Dual-ISA Testbenches & Memory Loader
    └── formal/                     # 9 GHDL std.textio Model-RTL Differential Testbenches (*_diff_tb.vhd)
```

---

## Architecture Overview

### 1. Unified Auto-Detection Translation Processor (`rtl/unified/unified_cpu.vhd`)
Integrates a 32-bit RISC-V execution engine (32-bit ALU, 32x32-bit Register File, byte-strobed sub-word memory steering, Machine-Mode CSRs & Trap Unit) with a **First-Instruction Auto Mode Detector** and a **Hack-to-RV32I Micro-Op Translator**:
- `auto_mode_detector.vhd`: Inspects the first instruction word fetched at `PC = 0x00000000` upon leaving reset (`isRiscvFirstInstr`) to automatically detect whether the binary is 16-bit Hack (`active_mode = '0'`) or 32-bit RISC-V (`active_mode = '1'`), latching the mode until the next reset.
- `hack_translator.vhd`: Translates Hack A-instructions and all 18 Hack C-instruction computation variants into 32-bit RISC-V micro-ops (`HackMicroOp`), mapping Hack $A \to x1$ and $D \to x2$.
- `unified_cpu.vhd`: Top-level dual-ISA CPU core executing both Hack and RISC-V machine code on a single unified datapath.

#### Unified Hack-Mode Addressing, Memory Mapping & Boot-Entry Contract
- **Byte-Addressed Program Counter (`rv.pc = 2 * hack_pc`)**: In `.hack` mode, the 32-bit byte-addressed `pc` maintains 2-byte alignment (`pc[0] = 0`). Sequential instructions advance `pc` by `+2`, and taken Hack jumps (`JGT`, `JEQ`, `JGE`, `JLT`, `JNE`, `JLE`, `JMP`) load `((A[15:0]).zeroExtend 32) <<< 1` (`2 * A`), so the 15-bit Hack word address is always `(pc >>> 1)[14:0]`. In standalone `Hack.Machine`, `fetchRom` indexes 16-bit `pcReg` while the external hardware ROM pin `pc` is 15-bit (`pcReg[14:0]`); `fetchRom_eq_pin_when_in_15bit` proves single-fetch ROM equivalence when `pcReg.toNat < 32768` (with `RomFits15Bit` capturing `rom.length ≤ 32768`).
- **16-Bit Memory Write Strobe & Unified Bus Mapping**: In `.hack` mode, `unified_cpu` emits the 15-bit word address in `data_addr[14:0]` (upper bits sign-extended from `A`) with `mem_wstrb = "0011"` on writes (`writeM = true`) and `"0000"` on reads. When attaching a single unified 32-bit byte-addressed RAM externally, a Hack word address `a15` maps to byte address `a15 << 1` (`hackWordToByteAddr`, `projectHackRamFromUnifiedMem`, `projectHackRam_write_eq`, `projectHackRam_write_ne`).
- **Reserved Hack `comp` Codes**: The Hack bisimulation theorems (`unified_hack_step_bisim`, `unified_runs_hack_rom_identically`) are scoped to the 18 standard Nand2Tetris `Comp` encodings (`Hack.isStandardComp`). For non-standard/reserved 6-bit `comp` encodings, `hack_translator.vhd` and `Unified.translateHack` deterministically fall back to `D + Y` (`ALU_ADD`), which differs from standalone `Hack.alu` (direct 6-bit control-bit evaluation).
- **Boot-Entry Contract (`isHackEntryWord`)**: Any 16-bit Hack entry word at `PC = 0` whose low 7 bits do not collide with the 10 executable 32-bit RISC-V base opcodes (`isHackEntryWord w16 = true`) deterministically boots into `.hack` mode. Quantitatively, **2,560 out of 32,768 Hack A-instructions** (e.g., `@19`) and **2,736 valid Hack instructions overall** collide with RV32I opcodes and boot into `.rv32i` mode; standard entry words such as `@16384` (`0x4000`, the `m2h` `crt0` stack-init instruction), `@256` (`0x0100`), `@15` (`0x000F`), `@0`, and `0;JMP` (`0xEA87`) satisfy `isHackEntryWord`.

### 2. Standalone 16-Bit Hack CPU Core (`rtl/hack/`)
- `alu.vhd`: 16-bit Nand2Tetris Hack ALU (`zx`, `nx`, `zy`, `ny`, `f`, `no`, `zr`, `ng`).
- `decode.vhd`: Instruction decoder for 16-bit Hack A-instructions and C-instructions.
- `cpu.vhd`: Standalone single-cycle 16-bit Hack CPU core (`A`, `D`, `PC`).

### 3. Standalone 32-Bit RISC-V RV32I CPU Core (`rtl/rv32i/`)
- `rv32i_types.vhd`: Package definitions for RISC-V opcodes, `funct3`/`funct7`, Machine CSR addresses, and ALU constants.
- `rv32i_regfile.vhd`: 32 x 32-bit Register File (with $x0$ hardwired to 0).
- `rv32i_alu.vhd`: 32-bit ALU (`ADD`, `SUB`, `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND`, `COPY_A`, `COPY_B`).
- `rv32i_decode.vhd`: 32-bit Instruction Decoder and immediate generator (`I`/`S`/`B`/`U`/`J` formats, 12-bit CSR address, 5-bit zero-extended CSR immediate).
- `rv32i_csrs.vhd`: Machine-Mode Control and Status Registers (`Zicsr`: `mstatus`, `misa`, `mie`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mip`) and trap/interrupt controller.
- `rv32i_cpu.vhd`: Standalone single-cycle RV32I + Zicsr processor core with sub-word memory access (`LB`, `LBU`, `LH`, `LHU`, `LW`, `SB`, `SH`, `SW`), 4-bit byte write strobe (`mem_wstrb`) & store byte-lane steering (`steerStore`), hardware interrupt lines (`timer_irq_in`, `ext_irq_in`, `sw_irq_in`), `JALR` LSB clearing, and Machine-Mode trap handling (`ECALL`, `EBREAK`, `MRET`).

---

## Formal Specification & Verification with Lean 4 (`formal/`)

In `hack_cpu`, **Lean 4 serves as the Single Source of Truth for the Processor ISA Specification and Dual-Mode Integration Design**, built with zero external dependencies using Lean 4's standard `BitVec` library and SAT bit-blasting (`Std.Tactic.BVDecide` / `bv_decide`).

Furthermore, `HackCpuFormal` acts as the **foundational execution layer** of a cross-project formal verification chain shared with `hack_tools`:
$$\text{High-Level Code (\texttt{M2h})} \longrightarrow \text{Assembly (\texttt{Has})} \longrightarrow \text{Machine Code} \longrightarrow \text{CPU Execution (\texttt{Hack.Machine} / \texttt{Unified.Machine})}$$
closing the entire specification chain mathematically in Lean 4 while binding every implementation layer (Python / C / VHDL) to the specification via deterministic oracle differential testing.

### 1. Layer Responsibilities & Structure
- **`Hack/` (`Alu.lean`, `Decode.lean`, `Cpu.lean`)**: Algebraic specification of the 16-bit Hack ISA (`Comp`, `AluCtrl`, `DestMask`, `JumpCond`, `Instr`), wire-level `decode`/`evalComb`/`step`, and a closed whole-machine semantics `Hack.Machine` (`Rom`, `Ram`, `stepMachine`, `runMachine`).
- **`Rv32i/` (`Alu.lean`, `Decode.lean`, `Csrs.lean`, `Cpu.lean`)**: Algebraic specification of the 32-bit RV32I + Zicsr + Machine-Trap architecture (`AluOp`, all 47 instructions in `Instr`, `CsrId`, `TrapCause`, structural $x0 = 0$ `RegFile`, 4-bit byte-strobed sub-word memory `steerStore`/`storeWstrb`/`applyByteStrobe`/`steerLoad`), and a closed whole-machine semantics `Rv32i.Machine` (`Rom`, `Mem`, `stepMachine`, `runMachine`).
- **`Unified/` (`ModeDetector.lean`, `Cpu.lean`, `Refinement.lean`)**: Integrated dual-ISA specification (`ExecMode`, reachable-only `ModeDetState`, 32-bit `HackMicroOp` translation `translateHack` & `evalHackMicroOp`, `Unified.Machine`) and machine-checked refinement / bisimulation theorems against standalone `Hack` and `Rv32i`.
- **`Audit.lean`, `Common/Prng.lean` & `*/Vectors.lean` (`Main.lean`)**: Compile-time axiom/`sorry`/README-identifier audit and deterministic golden-vector oracle layer emitting `.vec` traces (with `V1 <count>` headers) for all 9 RTL verification targets.

### 2. Mathematically Guaranteed Scope (Zero-`sorry`, No User-Defined Axioms)
All proofs contain **zero `sorry`** and **zero user-defined axioms**, enforced at build time by `Audit.lean` (`Lean.collectAxioms`) and `-DwarningAsError=true`. Theorems proved via `bv_decide` rely on Lean 4's standard axioms (`propext`, `Classical.choice`, `Quot.sound`) plus `bv_decide`'s native SAT certificate checker axioms (`_native.bv_decide.ax_*`), so the TCB is the Lean 4 kernel + `bv_decide` native checker + Lean compiler.
- **ALU, Decode/Encode & Sub-Word Memory Soundness**:
  - Bijection between 6-bit Hack control words and `AluCtrl`, closed-form arithmetic correctness of all 18 Hack `Comp` variants (`alu_comp_correct`), flag trichotomy (`alu_flags_trichotomy`), and equivalence of all 8 `JumpCond` variants with signed 16-bit relational comparisons.
  - Encoder/decoder roundtrip identity and injectivity theorems for Hack (`Hack.Instr.decode?_encode`) and all 47 RV32I + Zicsr + M-Trap instructions (`Rv32i.Instr.decode?_encode`, `Rv32i.Instr.encode_injective`, `encR`..`encFence`, immediate alignment & sign-extension), plus strict NOP semantics for all unmapped encodings (`step_invalid_instr_is_nop`) and representative per-instruction `step` specifications (`step_encode_lui`, `step_encode_add`, `step_encode_beq`, `step_encode_lw`, `step_encode_sw`, `step_encode_slli`, `step_encode_slt`, `step_encode_csrrs`, `step_encode_ecall`, `step_encode_ebreak`, `step_encode_mret`).
  - RV32I 32-bit ALU operations, 5-bit shift amount masking, unused opcode zero default (`rv32iAlu_unused_zero`), and all 6 branch comparisons (`evalBranch_spec`).
  - Sub-word Store-to-Load roundtrip theorems (`store_load_roundtrip_sb`, `store_load_roundtrip_sh`, `store_load_roundtrip_sw`) and untouched byte-lane preservation across all byte alignments.
- **CSR, Trap & Interrupt Priority Specification**:
  - Structural $x0 = 0$ register file invariance (`read_zero`, `write_zero`, `read_write_self`, `read_write_ne`).
  - Write-back identity across all CSRs (`writeCsr_readCsr_id`) and `CSRRS`/`CSRRC` with `wdata = 0` state preservation (`stepCsrs_set_clear_zero_noop`) under the `mepcAligned` (`mepc[1:0] = 0`) invariant — which holds at reset (`mepcAligned_default`) and is preserved by every CPU step (`step_preserves_mepc_aligned`) — alongside `misa`/`mip`/unmapped read-only preservation, trap entry / `MRET` `mstatus.MIE` $\leftrightarrow$ `MPIE` stack transitions, `MEI (11) > MSI (3) > MTI (7)` priority strictly over masked `mie &&& mip` (`pendingIrqCause?_masked_and_prioritized`), and asynchronous interrupt preemption without architectural side effects (`irq_preempts_without_side_effects`).
  - Same-register hazard theorems (`step_jalr_same_rd_rs1` for `JALR rd, rs1` with `rd = rs1`, and `step_csrrw_atomic_swap_mscratch` for `CSRRW rd, csr, rs1` with `rd = rs1`).
- **Unified Refinement, Bisimulation & Mode Isolation**:
  - **Micro-Op Translation Soundness (`translateHack_comp_sound`, `translateHack_standard_c_sound`)**: For every 16-bit operand pair $(D, Y)$ and every one of the 18 standard Hack `Comp` variants, executing the translated micro-op on the 32-bit `rv32iAlu` produces the exact 32-bit sign-extension of the 16-bit `Hack.alu` output and identical `zr`/`ng` flags.
  - **Single-Step & Whole-Program Bisimulation**:
    - `unified_rv32i_step_bisim`, `unified_runs_rv32i_rom_identically` & `unified_runs_rv32i_rom_with_irqs`: Model-level composition consistency proving that once `.rv32i` mode is latched, `Unified` steps identically to standalone `Rv32i` (including under arbitrary per-cycle external interrupt traces; RTL shared-datapath equivalence is bound separately via the 10k+ cycle `unified_cpu_diff_tb` trace).
    - `unified_hack_step_bisim` & `unified_runs_hack_rom_identically`: In `.hack` mode (for standard 18 `Comp` instructions with `reset = false`), `Unified` is step-by-step and whole-program (`ROM + RAM`) bisimilar to standalone `Hack` under `projHackState` (`A = x1[15:0]`, `D = x2[15:0]`, `PC = (pc >>> 1)[15:0]`) and 2-byte PC alignment (`HackPcAligned`).
  - **Mode Detector Persistence, Non-Interference & Reset State Erasure**: Once latched on cycle 0 (`rv32i_instr_boots_rv32i`, `hack_crt0_16384_boots_hack`), the execution mode persists across arbitrary instruction streams (`modeDet_multi_step_persistence`). While in `.hack` mode, `x0`, upper registers `x3..x31`, and `csrs` are never modified and external interrupt pins have zero effect (`unified_hack_mode_isolation`). Asserting `reset = true` erases the mode latch and all architectural state (`unified_reset_state_erasure`), preventing cross-mode state leakage.

### 3. Boundary with VHDL Implementation (Model-RTL Differential Verification)
The proven Lean 4 models compile to a native binary (`./formal/.lake/build/bin/gen-vectors`) that generates 9 deterministic `.vec` files combining boundary values, exhaustive instruction/control sweeps, hazard corner cases, and seeded pseudo-random execution traces. Nine GHDL VHDL-2008 differential testbenches in `testbench/formal/*_diff_tb.vhd` replay these vectors cycle-by-cycle against the RTL entities and assert exact pin-for-pin output equality:

| Layer | Golden Vector File | GHDL Differential Testbench | Target RTL Entity |
| :--- | :--- | :--- | :--- |
| **Hack** | `build_formal/hack_alu.vec` | `testbench/formal/hack_alu_diff_tb.vhd` | `rtl/hack/alu.vhd` |
| **Hack** | `build_formal/hack_decode.vec` | `testbench/formal/hack_decode_diff_tb.vhd` | `rtl/hack/decode.vhd` |
| **Hack** | `build_formal/hack_cpu.vec` | `testbench/formal/hack_cpu_diff_tb.vhd` | `rtl/hack/cpu.vhd` |
| **RV32I** | `build_formal/rv32i_alu.vec` | `testbench/formal/rv32i_alu_diff_tb.vhd` | `rtl/rv32i/rv32i_alu.vhd` |
| **RV32I** | `build_formal/rv32i_decode.vec` | `testbench/formal/rv32i_decode_diff_tb.vhd` | `rtl/rv32i/rv32i_decode.vhd` |
| **RV32I** | `build_formal/rv32i_csrs.vec` | `testbench/formal/rv32i_csrs_diff_tb.vhd` | `rtl/rv32i/rv32i_csrs.vhd` |
| **RV32I** | `build_formal/rv32i_cpu.vec` | `testbench/formal/rv32i_cpu_diff_tb.vhd` | `rtl/rv32i/rv32i_cpu.vhd` |
| **Unified** | `build_formal/auto_mode_detector.vec` | `testbench/formal/auto_mode_detector_diff_tb.vhd` | `rtl/unified/auto_mode_detector.vhd` |
| **Unified** | `build_formal/unified_cpu.vec` | `testbench/formal/unified_cpu_diff_tb.vhd` | `rtl/unified/unified_cpu.vhd` |

### 4. Explicit Non-Goals & Intentional Architectural Simplifications
The Lean 4 formal model intentionally abstracts away physical hardware implementation aspects that belong to RTL simulation, static timing analysis (STA), and gate-level equivalence checking:
- Physical clock tree timing, setup/hold slack, and maximum clock frequency ($f_{\max}$).
- Sub-cycle delta-cycle glitches, combinational hazards, or multi-stage pipeline timing hazards.
- Four-state/nine-state IEEE `std_logic` metavalue (`'U'`, `'X'`, `'Z'`, `'W'`) propagation during power-on or asynchronous reset.
- Post-synthesis and post-place-and-route gate-level netlist equivalence.

In addition, the RV32I + Zicsr Machine-Mode core makes the following **intentional ISA simplifications** (shared identically by Lean 4 and VHDL RTL):
- **No synchronous exception traps for illegal instructions or misaligned accesses**: Every encoding with `Rv32i.Instr.decode? w = none` (unknown opcodes, non-RV32I R-type or I-type-shift `funct7` values, invalid `LOAD`/`STORE`/`BRANCH`/`JALR` `funct3`, reserved `SYSTEM funct3 = 100`, and `ECALL`/`EBREAK`/`MRET` with non-zero `rd`/`rs1`) suppresses memory/register/CSR writes and advances `PC` by `+4` as a strict NOP (`step_invalid_instr_is_nop`) rather than raising an illegal-instruction exception (`mcause = 2`). Unmapped CSR reads return `0` without trapping.
- **No misaligned load/store/branch exceptions**: Sub-word loads/stores operate within the addressed 32-bit word (`SW` asserts `wstrb = 1111` on `wordIndex addr`); misaligned branch/jump targets do not raise instruction-address-misaligned exceptions (`mcause = 0`).
- **Simplified CSR WARL fields & misaligned-PC interrupt return**: `mepc[1:0]` is hardwired to `00` (`IALIGN = 32` per Privileged Spec §3.1.14), while `mtvec` (no vectored `MODE` masking) and `mstatus` (e.g., `MPP` / reserved bits) store all written bits directly without full WARL bit-masking. Because misaligned jumps do not trap, if an asynchronous interrupt occurs while `pc[1] = 1`, `mepc` saves `pc &&& 0xFFFFFFFC` and `MRET` returns to the 4-byte-aligned address rather than `pc`.
- **Standalone vs. Unified Hack reset semantics**: Standalone `rtl/hack/cpu.vhd` follows Nand2Tetris semantics (resetting only `PC` while preserving `A`/`D` and not gating `writeM`), whereas `rtl/unified/unified_cpu.vhd` erases all registers, CSRs, and the mode latch on reset and suppresses `memWrite` (`unified_reset_state_erasure`).

---

## Simulation & Testing with Open Source Tools

This project uses **[GHDL](https://ghdl.github.io/ghdl/)** (VHDL-2008 standard), **[Lean 4](https://lean-lang.org/)** (`elan` / `lake`), **[GTKWave](http://gtkwave.sourceforge.net/)**, **[riscv-arch-test](https://github.com/riscv-non-isa/riscv-arch-test)**, and **[GitHub Actions](https://github.com/features/actions)** for Continuous Integration (CI).

### Prerequisites

#### On Fedora Linux:
```bash
sudo dnf install -y ghdl gtkwave make python3 gcc-riscv64-linux-gnu qemu-system-riscv
```

#### On Ubuntu / Debian:
```bash
sudo apt-get update
sudo apt-get install -y ghdl gtkwave make python3 gcc-riscv64-linux-gnu qemu-system-misc
```

#### Lean 4 Toolchain (for Formal Verification):
Install [elan](https://github.com/leanprover/elan); the pinned version in `formal/lean-toolchain` will be selected automatically:
```bash
curl -sSf https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh | sh
```

### Initializing Submodules

Cloning repository with submodules:
```bash
git clone --recursive https://github.com/takayuki-nagata/hack_cpu.git
```

Or initialize submodules in an existing clone:
```bash
git submodule update --init --recursive
```

---

## Running Test Suites

Run all handwritten testbenches and architectural compliance tests:
```bash
make test
```

Run specific test targets:
```bash
make test-arch-compliance  # Run official riscv-arch-test on unified_cpu (45 cases: 39 RV32I + 6 Zicsr) verified against qemu-system-riscv32 (standalone rv32i_cpu is tested via make test-rv32i / make test-formal-rv32i)
make test-compliance       # Run RISC-V VHDL spec compliance testbench
make test-csr              # Test Machine-Mode CSRs & Trap Unit
make test-unified          # Test Unified Dual-ISA Auto-Detection Core
make test-hack             # Test Standalone Hack 16-bit CPU Core
make test-rv32i            # Test Standalone RISC-V 32-bit CPU Core
```

### Lean 4 Formal Verification & Model-RTL Differential Testing

Requires [Lean 4 (`elan`)](https://lean-lang.org/) matching `formal/lean-toolchain` and `ghdl`:

```bash
make formal-build           # Check all Lean 4 proofs, run axiom/sorry & README identifier audit, build gen-vectors
make formal-gen             # Generate all 9 golden vector files in build_formal/*.vec
make test-formal-hack       # Run Hack 16-bit ALU, Decode & CPU differential tests against RTL
make test-formal-rv32i-unit # Run RV32I ALU, Decode & CSRs unit differential tests against RTL
make test-formal-rv32i      # Run RV32I unit + top-level CPU differential tests against RTL
make test-formal-unified    # Run Auto Mode Detector & Unified dual-ISA CPU differential tests against RTL
make test-formal            # Build Lean 4 proofs, generate all 9 golden traces, and run all 9 GHDL diff testbenches
```

---

## Waveform Inspection

To simulate and open the generated VCD waveform in GTKWave:
```bash
make wave
```

Clean build outputs:
```bash
make clean
```
