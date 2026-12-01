#!/usr/bin/env python3
# Copyright 2026 Takayuki Nagata All Rights Reserved.
# RISC-V Architectural Compliance Test Automation Harness

import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

# Tool discovery
GCC_BIN = shutil.which("riscv64-linux-gnu-gcc") or shutil.which("riscv64-unknown-elf-gcc")
OBJCOPY_BIN = shutil.which("riscv64-linux-gnu-objcopy") or shutil.which("riscv64-unknown-elf-objcopy")
NM_BIN = shutil.which("riscv64-linux-gnu-nm") or shutil.which("riscv64-unknown-elf-nm")
GHDL_BIN = shutil.which("ghdl")
QEMU_BIN = shutil.which("qemu-system-riscv32")

REPO_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VENDOR_DIR = os.path.join(REPO_DIR, "vendor")
ARCH_TEST_DIR = os.path.join(VENDOR_DIR, "riscv-arch-test")
BUILD_DIR = os.path.join(REPO_DIR, "build_arch_test")
TARGET_ENV_DIR = os.path.join(REPO_DIR, "scripts", "target_env")
TARGET_ENV_QEMU_DIR = os.path.join(REPO_DIR, "scripts", "target_env_qemu")
LINKER_SCRIPT = os.path.join(REPO_DIR, "scripts", "link.ld")

RAM_BASE = 0x80000000
MAX_CYCLES = 200000

VHDL_RTL_FILES = [
    os.path.join("rtl", "rv32i", "rv32i_types.vhd"),
    os.path.join("rtl", "rv32i", "rv32i_regfile.vhd"),
    os.path.join("rtl", "rv32i", "rv32i_alu.vhd"),
    os.path.join("rtl", "rv32i", "rv32i_decode.vhd"),
    os.path.join("rtl", "rv32i", "rv32i_csrs.vhd"),
    os.path.join("rtl", "unified", "auto_mode_detector.vhd"),
    os.path.join("rtl", "unified", "hack_translator.vhd"),
    os.path.join("rtl", "unified", "unified_cpu.vhd"),
    os.path.join("testbench", "unified", "tb_hex_runner.vhd"),
]


def run_cmd(cmd, cwd=None, timeout=60):
    try:
        res = subprocess.run(
            cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, timeout=timeout
        )
        return res.returncode, res.stdout, res.stderr
    except subprocess.TimeoutExpired as e:
        stdout = e.stdout.decode("utf-8", errors="replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
        return 124, stdout, f"Command timed out after {timeout}s"


def check_tools():
    missing = []
    for name, val in [
        ("riscv64-linux-gnu-gcc / riscv64-unknown-elf-gcc", GCC_BIN),
        ("riscv64-linux-gnu-objcopy / riscv64-unknown-elf-objcopy", OBJCOPY_BIN),
        ("riscv64-linux-gnu-nm / riscv64-unknown-elf-nm", NM_BIN),
        ("ghdl", GHDL_BIN),
        ("qemu-system-riscv32", QEMU_BIN),
    ]:
        if not val:
            missing.append(name)
    if missing:
        print("[ERROR] Missing required tools: " + ", ".join(missing))
        sys.exit(1)


def setup_repo():
    os.makedirs(VENDOR_DIR, exist_ok=True)
    os.makedirs(BUILD_DIR, exist_ok=True)

    test_src = os.path.join(ARCH_TEST_DIR, "tests", "rv32i", "I")
    if not os.path.exists(test_src) or not os.listdir(test_src):
        print("[INFO] Initializing Git submodule vendor/riscv-arch-test...")
        code, _, err = run_cmd(["git", "submodule", "update", "--init", "--recursive"], cwd=REPO_DIR)
        if code != 0 or not os.path.exists(test_src):
            print(f"[WARNING] Submodule update failed, attempting fallback clone: {err}")
            code, _, err = run_cmd([
                "git", "clone", "--depth", "1",
                "https://github.com/riscv-non-isa/riscv-arch-test.git", ARCH_TEST_DIR
            ])
            if code != 0:
                print(f"[ERROR] Failed to clone riscv-arch-test: {err}")
                sys.exit(1)


def compile_vhdl(build_dir=BUILD_DIR, src_root=REPO_DIR):
    os.makedirs(build_dir, exist_ok=True)
    for vf in VHDL_RTL_FILES:
        fpath = os.path.join(src_root, vf)
        code, _, err = run_cmd([GHDL_BIN, "-a", "--std=08", fpath], cwd=build_dir)
        if code != 0:
            print(f"[ERROR] Failed to analyze {vf}: {err}")
            return False

    code, _, err = run_cmd([GHDL_BIN, "-e", "--std=08", "tb_hex_runner"], cwd=build_dir)
    if code != 0:
        print(f"[ERROR] Failed to elaborate tb_hex_runner: {err}")
        return False
    return True


def compile_elf(s_file, elf_path, target_env_dirs):
    tname = os.path.basename(s_file).replace(".S", "")
    env_inc_dir = os.path.join(ARCH_TEST_DIR, "tests", "env")
    rv32i_inc_dir = os.path.join(ARCH_TEST_DIR, "tests", "rv32i")
    cmd = [
        GCC_BIN, "-march=rv32i_zicsr", "-mabi=ilp32", "-nostdlib", "-static",
        "-Wl,--build-id=none", "-Wl,-N",
    ]
    for inc in target_env_dirs:
        cmd.extend(["-I", inc])
    cmd.extend([
        "-I", env_inc_dir,
        "-I", rv32i_inc_dir,
        "-DTEST_CASE_1=1",
        "-DTEST_XLEN=32",
        "-DTEST_FLEN=0",
        f"-DTEST_FILE=\"{tname}.S\"",
        "-T", LINKER_SCRIPT,
        s_file, "-o", elf_path,
    ])
    return run_cmd(cmd)


def get_signature_range(elf_path):
    code, out, err = run_cmd([NM_BIN, elf_path])
    if code != 0:
        return None, None, f"nm failed: {err}"
    syms = {}
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[2] in ("begin_signature", "end_signature"):
            syms[parts[2]] = int(parts[0], 16)
    if "begin_signature" not in syms or "end_signature" not in syms:
        return None, None, "begin_signature/end_signature not found in ELF"
    start_addr = syms["begin_signature"]
    end_addr = syms["end_signature"]
    if start_addr < RAM_BASE or end_addr <= start_addr or (start_addr % 4 != 0) or (end_addr % 4 != 0):
        return None, None, f"invalid signature range 0x{start_addr:08X}..0x{end_addr:08X}"
    return (start_addr - RAM_BASE) // 4, (end_addr - RAM_BASE) // 4, None


def convert_elf_to_hex(elf_path, hex_path):
    bin_path = elf_path + ".bin"
    code, _, _ = run_cmd([OBJCOPY_BIN, "-O", "binary", elf_path, bin_path])
    if code != 0 or not os.path.exists(bin_path):
        return False

    with open(bin_path, "rb") as f:
        data = f.read()

    if len(data) == 0:
        return False

    with open(hex_path, "w") as f:
        for i in range(0, len(data), 4):
            chunk = data[i:i + 4]
            if len(chunk) < 4:
                chunk = chunk.ljust(4, b"\x00")
            val = int.from_bytes(chunk, byteorder="little")
            f.write(f"{val:08X}\n")

    return True


def run_qemu_reference(qemu_elf, expected_words):
    cmd = [
        QEMU_BIN,
        "-machine", "virt",
        "-cpu", "rv32,c=false,zicsr=true,zifencei=true",
        "-bios", "none",
        "-nographic",
        "-monitor", "none",
        "-kernel", qemu_elf,
    ]
    code, out, err = run_cmd(cmd, timeout=30)
    if code != 0:
        return None, f"QEMU exited with code {code}: {err.strip()}"
    words = [line.strip().upper() for line in out.splitlines() if re.fullmatch(r"[0-9A-Fa-f]{8}", line.strip())]
    if len(words) != expected_words:
        return None, f"QEMU dumped {len(words)} signature words, expected {expected_words}"
    return words, None


def run_dut_sim(hex_file, sig_file, sig_start, sig_end, build_dir=BUILD_DIR, max_cycles=MAX_CYCLES):
    sim_cmd = [
        GHDL_BIN, "-r", "--std=08", "tb_hex_runner",
        f"-gHEX_FILE_NAME={hex_file}",
        f"-gSIGNATURE_FILE_NAME={sig_file}",
        f"-gSIG_START_WORD={sig_start}",
        f"-gSIG_END_WORD={sig_end}",
        f"-gMAX_CYCLES={max_cycles}",
    ]
    code, out, err = run_cmd(sim_cmd, cwd=build_dir, timeout=120)
    if code != 0:
        return None, f"GHDL exited with code {code}: {(out + err).strip()}"
    if not os.path.exists(sig_file):
        return None, "DUT did not produce signature file"
    with open(sig_file, "r") as f:
        words = [line.strip().upper() for line in f if line.strip()]
    expected_words = sig_end - sig_start
    if len(words) != expected_words:
        return None, f"DUT dumped {len(words)} signature words, expected {expected_words}"
    return words, None


def run_single_test(s_file, build_dir=BUILD_DIR):
    tname = os.path.basename(s_file).replace(".S", "")
    dut_elf = os.path.join(build_dir, f"{tname}.dut.elf")
    qemu_elf = os.path.join(build_dir, f"{tname}.qemu.elf")
    hex_file = os.path.join(build_dir, f"{tname}.hex")
    sig_file = os.path.join(build_dir, f"{tname}.dut.sig")

    code, _, err = compile_elf(s_file, dut_elf, [TARGET_ENV_DIR])
    if code != 0:
        return False, f"DUT GCC compilation failed: {err.strip()}"

    code, _, err = compile_elf(s_file, qemu_elf, [TARGET_ENV_QEMU_DIR, TARGET_ENV_DIR])
    if code != 0:
        return False, f"QEMU GCC compilation failed: {err.strip()}"

    dut_start, dut_end, sym_err = get_signature_range(dut_elf)
    if sym_err:
        return False, f"DUT ELF symbol error: {sym_err}"
    qemu_start, qemu_end, sym_err = get_signature_range(qemu_elf)
    if sym_err:
        return False, f"QEMU ELF symbol error: {sym_err}"
    if (dut_start, dut_end) != (qemu_start, qemu_end):
        return False, f"Signature layout mismatch: DUT=({dut_start},{dut_end}) vs QEMU=({qemu_start},{qemu_end})"

    if not convert_elf_to_hex(dut_elf, hex_file):
        return False, "Hex conversion failed"

    expected_words = dut_end - dut_start
    ref_sig, ref_err = run_qemu_reference(qemu_elf, expected_words)
    if ref_err:
        return False, f"Reference error: {ref_err}"

    dut_sig, dut_err = run_dut_sim(hex_file, sig_file, dut_start, dut_end, build_dir=build_dir)
    if dut_err:
        return False, f"Simulation error: {dut_err}"

    mismatches = []
    for idx, (exp_w, got_w) in enumerate(zip(ref_sig, dut_sig)):
        if exp_w != got_w:
            mismatches.append(f"word[{idx}]: exp={exp_w} got={got_w}")
            if len(mismatches) >= 5:
                break
    if mismatches:
        return False, f"Signature mismatch ({len(mismatches)}+ diffs): " + "; ".join(mismatches)

    active_words = sum(1 for w in ref_sig if w != "DEADBEEF")
    return True, f"{active_words} active / {expected_words} total words matched qemu-system-riscv32"


def discover_tests(test_filter=None):
    test_dirs = [
        os.path.join(ARCH_TEST_DIR, "tests", "rv32i", "I"),
        os.path.join(ARCH_TEST_DIR, "tests", "rv32i", "Zicsr"),
    ]
    test_files = []
    for td in test_dirs:
        test_files.extend(glob.glob(os.path.join(td, "*.S")))
    test_files = sorted(test_files)
    if test_filter:
        test_files = [f for f in test_files if test_filter in os.path.basename(f)]
    return test_files


def run_tests(test_filter=None):
    test_files = discover_tests(test_filter)
    if not test_files:
        print("[ERROR] No test .S files found in riscv-arch-test directory.")
        return False

    print(f"[INFO] Discovered {len(test_files)} riscv-arch-test assembly test files (I + Zicsr).")
    passed = 0
    failed = 0

    for s_file in test_files:
        tname = os.path.basename(s_file).replace(".S", "")
        ok, msg = run_single_test(s_file, build_dir=BUILD_DIR)
        if ok:
            print(f"[PASS] {tname} ({msg})")
            passed += 1
        else:
            print(f"[FAIL] {tname}: {msg}")
            failed += 1

    print("\n" + "=" * 60)
    print(f"RISC-V Architectural Compliance Test Results: {passed} PASSED, {failed} FAILED out of {len(test_files)} tests.")
    print("=" * 60)
    return failed == 0


def run_negative_self_tests():
    print("[INFO] Running F-01/RE-05 negative self-tests (positive control + empty hex + signature/sim failure checks)...")
    add_test = os.path.join(ARCH_TEST_DIR, "tests", "rv32i", "I", "I-add-00.S")
    sub_test = os.path.join(ARCH_TEST_DIR, "tests", "rv32i", "I", "I-sub-00.S")
    for sample in (add_test, sub_test):
        if not os.path.exists(sample):
            print(f"[ERROR] Sample test not found: {sample}")
            return False

    all_ok = True

    # Positive control: unmutated RTL + QEMU reference MUST PASS first
    pos_ok, pos_msg = run_single_test(add_test, build_dir=BUILD_DIR)
    if not pos_ok:
        print(f"[FAIL][POS] Unmutated I-add-00 positive control FAILED: {pos_msg}")
        return False
    print(f"[PASS][POS] Unmutated I-add-00 positive control passed ({pos_msg}).")

    with tempfile.TemporaryDirectory(prefix="arch_neg_") as tmpdir:
        # Case 1: Empty hex file must fail tb_hex_runner specifically with "loaded 0 words"
        empty_hex = os.path.join(tmpdir, "empty.hex")
        with open(empty_hex, "w") as f:
            f.write("")
        sig_out = os.path.join(tmpdir, "empty.sig")
        _, err = run_dut_sim(empty_hex, sig_out, 0, 4, build_dir=BUILD_DIR, max_cycles=100)
        if err is None or "loaded 0 words" not in err:
            print(f"[FAIL][NEG] Empty hex did not fail with 'loaded 0 words' (got: {err})")
            all_ok = False
        else:
            print("[PASS][NEG] Empty hex rejected with 'loaded 0 words' as expected.")

        # Helper to copy rtl+testbench, apply a mutation, compile, and assert expected failure reason
        def test_mutation(label, test_s, rel_path, old_str, new_str, expected_reason):
            nonlocal all_ok
            mut_root = os.path.join(tmpdir, label)
            mut_build = os.path.join(mut_root, "build")
            shutil.copytree(os.path.join(REPO_DIR, "rtl"), os.path.join(mut_root, "rtl"))
            shutil.copytree(os.path.join(REPO_DIR, "testbench"), os.path.join(mut_root, "testbench"))
            target_file = os.path.join(mut_root, rel_path)
            with open(target_file, "r") as f:
                src = f.read()
            if old_str not in src:
                print(f"[FAIL][NEG] Mutation anchor not found in {rel_path} for {label}")
                all_ok = False
                return
            with open(target_file, "w") as f:
                f.write(src.replace(old_str, new_str, 1))
            if not compile_vhdl(build_dir=mut_build, src_root=mut_root):
                print(f"[FAIL][NEG] Mutated VHDL failed to compile for {label}")
                all_ok = False
                return
            ok, msg = run_single_test(test_s, build_dir=mut_build)
            if ok:
                print(f"[FAIL][NEG] Mutation '{label}' unexpectedly PASSED!")
                all_ok = False
            elif expected_reason not in msg:
                print(f"[FAIL][NEG] Mutation '{label}' failed for wrong reason (expected '{expected_reason}', got: {msg})")
                all_ok = False
            else:
                print(f"[PASS][NEG] Mutation '{label}' detected via '{expected_reason}' ({msg[:90]}...)")

        # Case 2: Signature mismatch path (ALU_SUB mutated to ADD on I-sub-00.S)
        test_mutation(
            "sub_as_add",
            sub_test,
            os.path.join("rtl", "rv32i", "rv32i_alu.vhd"),
            "res_int <= std_logic_vector(signed(a) - signed(b));",
            "res_int <= std_logic_vector(signed(a) + signed(b));",
            "Signature mismatch",
        )

        # Case 3: ALU result stuck at zero (simulation timeout / halt failure)
        test_mutation(
            "alu_zero",
            add_test,
            os.path.join("rtl", "rv32i", "rv32i_alu.vhd"),
            "result <= res_int;",
            "result <= (others => '0');",
            "Simulation error",
        )

        # Case 4: PC frozen (simulation timeout)
        test_mutation(
            "pc_frozen",
            add_test,
            os.path.join("rtl", "unified", "unified_cpu.vhd"),
            "pc_reg <= next_pc;",
            "pc_reg <= pc_reg;",
            "timed out",
        )

    return all_ok


def main():
    parser = argparse.ArgumentParser(description="RISC-V Architectural Compliance Test Harness")
    parser.add_argument("--filter", help="Only run tests whose filename contains this substring")
    parser.add_argument("--self-test-negative", action="store_true",
                        help="Run negative tests verifying empty hex and mutated RTL fail")
    args = parser.parse_args()

    check_tools()
    setup_repo()
    print("[INFO] Compiling VHDL entities with GHDL...")
    if not compile_vhdl():
        sys.exit(1)

    if args.self_test_negative:
        if not run_negative_self_tests():
            sys.exit(1)
        sys.exit(0)

    if not run_tests(test_filter=args.filter):
        sys.exit(1)


if __name__ == "__main__":
    main()
