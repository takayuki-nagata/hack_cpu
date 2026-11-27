# Hack & RISC-V RV32I VHDL CPU Core Implementation

A modern VHDL-2008 implementation of both the **Nand2Tetris 16-bit Hack CPU**, the **32-bit RISC-V RV32I Processor Core**, and a **Unified Auto-Detection Micro-Op Translation CPU Core** with **100% Official RISC-V Architectural Test Compliance (`riscv-arch-test`)** and **Lean 4 Formal ISA Verification & Model-RTL Differential Testing**.

---

## Project Structure

```
hack_cpu/
├── Makefile                        # Build & Test targets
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
├── rtl/                            # RTL Design Sources
│   ├── hack/                       # Standalone 16-bit Hack CPU RTL (alu.vhd, decode.vhd, cpu.vhd)
│   ├── rv32i/                      # Standalone 32-bit RISC-V RV32I CPU RTL (rv32i_types.vhd, etc.)
│   └── unified/                    # Unified Micro-Op Translation CPU RTL (unified_cpu.vhd, etc.)
├── formal/                         # Lean 4 Formal ISA Models, Proofs & Golden Vector Generator
│   ├── lean-toolchain              # Pinned Lean 4 toolchain version
│   ├── lakefile.toml               # Zero-dependency Lake build configuration
│   └── HackCpuFormal/              # Executable formal specifications & bv_decide proofs
│       ├── Common/                 # Deterministic PRNG, boundary values & hex/bin formatters
│       ├── Hack/                   # Hack 16-bit ISA model, proofs & vector generator
│       ├── Rv32i/                  # RV32I + Zicsr ISA model, proofs & vector generator
│       └── Unified/                # Mode detector, Unified model & refinement theorems
└── testbench/                      # Testbenches
    ├── hack/                       # Hack 16-bit Testbenches
    ├── rv32i/                      # RV32I Testbenches & Compliance Test Suite
    ├── unified/                    # Unified Dual-ISA Testbenches & Memory Loader
    └── formal/                     # GHDL std.textio Model-RTL Differential Testbenches
```

---

## Architecture Overview

### 1. Unified Auto-Detection Translation Processor (`rtl/unified/unified_cpu.vhd`)
Integrates a 32-bit RISC-V execution engine (32-bit ALU, 32x32-bit Register File, sub-word load steering) with a **First-Instruction Auto Mode Detector** and a **Hack-to-RV32I Micro-Op Translator**:
- `auto_mode_detector.vhd`: Inspects the instruction fetched at `PC = 0x00000000` on reset to automatically detect whether the binary is 16-bit Hack or 32-bit RISC-V.
- `hack_translator.vhd`: Translates all 18 Hack C-instruction computation variants and A-instructions into 32-bit RISC-V micro-ops (mapping Hack $A \to x1$ and $D \to x2$).
- `unified_cpu.vhd`: Top-level CPU core executing both Hack and RISC-V machine code seamlessly.

### 2. Standalone 16-Bit Hack CPU Core (`rtl/hack/`)
- `alu.vhd`: 16-bit ALU (numeric_std).
- `decode.vhd`: Instruction decoder for Hack A-instructions and C-instructions.
- `cpu.vhd`: Top-level Hack CPU core.

### 3. Standalone 32-Bit RISC-V RV32I CPU Core (`rtl/rv32i/`)
- `rv32i_types.vhd`: Package definitions for RISC-V opcodes, funct3/funct7, Machine CSR addresses, and ALU constants.
- `rv32i_regfile.vhd`: 32 x 32-bit Register File (with $x0$ hardwired to 0).
- `rv32i_alu.vhd`: 32-bit ALU.
- `rv32i_decode.vhd`: 32-bit Instruction Decoder and immediate generator (with 12-bit CSR address and zero-extended immediate extraction).
- `rv32i_csrs.vhd`: Machine-Mode Control and Status Registers (`Zicsr`: `mstatus`, `mie`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`, `mip`) and trap/interrupt unit for Zephyr RTOS readiness.
- `rv32i_cpu.vhd`: Top-level RISC-V RV32I single-cycle processor core with sub-word memory access (`LB`, `LBU`, `LH`, `LHU`, `LW`, `SB`, `SH`, `SW`), external hardware interrupt inputs (`timer_irq_in`, `ext_irq_in`, `sw_irq_in`), Spec JALR LSB masking, and system trap vectoring (`ECALL`, `EBREAK`, `MRET`).

---

## Formal Verification with Lean 4 (`formal/`)

To verify ISA conformance beyond handwritten testbenches, this repository includes an **Executable Formal Specification & Model-RTL Differential Testing** suite built with **Lean 4** (zero external dependencies, using standard `BitVec` and the built-in SAT bit-blaster `Std.Tactic.BVDecide` / `bv_decide`):

- **Hack 16-bit Core (`formal/HackCpuFormal/Hack/`)**: Machine-checked proofs of all 18 Nand2Tetris ALU operations over the full $2^{16} \times 2^{16}$ input space, `zr`/`ng` mutual exclusion, A-instruction invariants, all 8 jump conditions vs. signed 16-bit comparisons, and all 8 `dest` combinations (including simultaneous `AD`/`AMD` writes).
- **RV32I + Zicsr Core (`formal/HackCpuFormal/Rv32i/`)**: Machine-checked proofs of 32-bit ALU operations and 5-bit shift masking, immediate alignment/sign-extension (I/S/B/U/J), `x0` hardwired-zero invariant, `JALR` LSB masking, sub-word load zero/sign extension, `misa` read-only invariant, and trap/`MRET` `mstatus.MIE`/`MPIE` transitions.
- **Unified Dual-ISA Core (`formal/HackCpuFormal/Unified/`)**: Auto mode detector latch invariants and **refinement theorems** proving that the Unified core refines the standalone RV32I and Hack ISA specifications in each mode.
- **Model-RTL Equivalence (`testbench/formal/`)**: The proven Lean 4 models compile directly to a native golden-oracle CLI (`gen-vectors`) that emits boundary-value, exhaustive-instruction, and seeded-random traces (`.vec`), which GHDL VHDL-2008 testbenches replay cycle-by-cycle against the RTL with zero-mismatch assertions.

---

## Simulation & Testing with Open Source Tools

This project uses **[GHDL](https://ghdl.github.io/ghdl/)** (VHDL-2008 standard), **[Lean 4](https://lean-lang.org/)** (`elan` / `lake`), **[GTKWave](http://gtkwave.sourceforge.net/)**, **[riscv-arch-test](https://github.com/riscv-non-isa/riscv-arch-test)**, and **[GitHub Actions](https://github.com/features/actions)** for Continuous Integration (CI).

### Prerequisites

#### On Fedora Linux:
```bash
sudo dnf install -y ghdl gtkwave make python3 gcc-riscv64-linux-gnu
```

#### On Ubuntu / Debian:
```bash
sudo apt-get update
sudo apt-get install -y ghdl gtkwave make python3 gcc-riscv64-linux-gnu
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

Run all testbenches and architectural compliance tests:
```bash
make test
```

Run specific test targets:
```bash
make test-arch-compliance  # Run official riscv-arch-test (45 assembly test cases: 39 RV32I + 6 Zicsr)
make test-compliance       # Run RISC-V VHDL spec compliance testbench
make test-csr              # Test Machine-Mode CSRs & Trap Unit
make test-unified          # Test Unified Dual-ISA Auto-Detection Core
make test-hack             # Test Standalone Hack 16-bit CPU Core
make test-rv32i            # Test Standalone RISC-V 32-bit CPU Core
```

### Lean 4 Formal Verification & Model-RTL Differential Testing

Requires [Lean 4 (`elan`)](https://lean-lang.org/) matching `formal/lean-toolchain` and `ghdl`:

```bash
make test-formal            # Build Lean 4 proofs, generate golden traces, and run all 3 core diff tests
make formal-build           # Check all Lean 4 ISA proofs (BitVec + bv_decide) and build vector generator
make formal-gen             # Generate golden test traces from the proven Lean 4 models
make test-formal-hack       # Run Hack 16-bit ALU/Decode/CPU differential tests against RTL
make test-formal-rv32i-unit # Run RV32I ALU/Decode differential tests against RTL
make test-formal-rv32i      # Run RV32I ALU/Decode/CPU differential tests against RTL
make test-formal-unified    # Run Unified dual-ISA CPU differential test against RTL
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
