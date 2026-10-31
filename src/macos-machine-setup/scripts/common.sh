# Same output helpers as common.ps1 on the Windows side
write_ok() { printf '  \033[32m[OK] %s\033[0m\n' "$1"; }
write_skip() { printf '  \033[33m[SKIP] %s\033[0m\n' "$1"; }
write_err() { printf '  \033[31m[ERROR] %s\033[0m\n' "$1"; }