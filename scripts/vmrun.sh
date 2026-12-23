#!/usr/bin/env bash
# Usage: vmrun.sh <script.ps1> [param=value ...]   -> runs on the SQL VM via az vm run-command invoke, prints stdout/stderr
set -euo pipefail
. "$(dirname "$0")/env.sh"
f="$1"; shift
args=()
[ $# -gt 0 ] && args=(--parameters "$@")
az vm run-command invoke -g "$RG" -n "$VM_NAME" --command-id RunPowerShellScript --scripts @"$f" ${args[@]+"${args[@]}"} \
  --query "value[].message" -o tsv
