#!/usr/bin/env bash

set -u

check_tool() {
    local name="$1"
    local version_command="$2"
    local path

    path="$(command -v "$name" 2>/dev/null || true)"
    if [[ -z "$path" ]]; then
        printf '%-28s %s\n' "$name" "NOT FOUND"
        return
    fi

    printf '%-28s FOUND  %-45s ' "$name" "$path"
    bash -c "$version_command" 2>&1 | head -n 1
}

printf '%s\n' "RVTrace-Lite environment inventory"
check_tool vivado 'vivado -version'
check_tool verilator 'verilator --version'
check_tool iverilog 'iverilog -V'
check_tool vvp 'vvp -V'
check_tool gtkwave 'gtkwave --version'
check_tool python3 'python3 --version'
check_tool riscv64-unknown-elf-gcc 'riscv64-unknown-elf-gcc --version'
check_tool riscv32-unknown-elf-gcc 'riscv32-unknown-elf-gcc --version'
check_tool make 'make --version'
check_tool git 'git --version'

python3 - <<'PY'
import importlib.util

print("Python modules")
for module in ("pytest", "serial", "matplotlib", "pandas"):
    status = "FOUND" if importlib.util.find_spec(module) else "NOT FOUND"
    print(f"{module:<28} {status}")
PY
