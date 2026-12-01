import HackCpuFormal.Hack.Vectors
import HackCpuFormal.Rv32i.Vectors
import HackCpuFormal.Unified.Vectors

private def writeLines (path : System.FilePath) (lines : List String) : IO Unit := do
  let header := s!"V1 {lines.length}"
  let content := String.intercalate "\n" (header :: lines) ++ "\n"
  IO.FS.writeFile path content
  IO.println s!"  wrote {path} ({lines.length} vectors)"

def main (args : List String) : IO Unit := do
  let outDir : System.FilePath := args.headD "build_formal"
  let target := (args.drop 1).headD "all"
  IO.FS.createDirAll outDir
  if target == "all" || target == "hack" then
    IO.println "[gen-vectors] Generating Hack 16-bit golden traces..."
    writeLines (outDir / "hack_alu.vec") HackCpuFormal.Hack.genAluVectors
    writeLines (outDir / "hack_decode.vec") HackCpuFormal.Hack.genDecodeVectors
    writeLines (outDir / "hack_cpu.vec") HackCpuFormal.Hack.genCpuTrace
  if target == "all" || target == "rv32i" then
    IO.println "[gen-vectors] Generating RV32I 32-bit golden traces..."
    writeLines (outDir / "rv32i_alu.vec") HackCpuFormal.Rv32i.genAluVectors
    writeLines (outDir / "rv32i_decode.vec") HackCpuFormal.Rv32i.genDecodeVectors
    writeLines (outDir / "rv32i_csrs.vec") HackCpuFormal.Rv32i.genCsrsVectors
    writeLines (outDir / "rv32i_cpu.vec") HackCpuFormal.Rv32i.genCpuTrace
  if target == "all" || target == "unified" then
    IO.println "[gen-vectors] Generating Unified dual-ISA golden traces..."
    writeLines (outDir / "auto_mode_detector.vec") HackCpuFormal.Unified.genModeDetVectors
    writeLines (outDir / "unified_cpu.vec") HackCpuFormal.Unified.genUnifiedTrace
