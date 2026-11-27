import HackCpuFormal.Common.Prng

def main (args : List String) : IO Unit := do
  let outDir := args.headD "build_formal"
  IO.FS.createDirAll outDir
  IO.println s!"gen-vectors initialized (output dir: {outDir})"
