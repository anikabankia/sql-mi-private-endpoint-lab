#!/usr/bin/env bash
# Usage: runsql.sh <file.sql> <result-name> [sqlcmd-server-args] [-- var=val ...]
# Runs T-SQL on the VM with sqlcmd (local: -S . -E as SYSTEM, or e.g. "-S <mi-fqdn> -U user -P pw -C" for MI),
# saves output on VM to C:\lab\results\<result-name>.txt and copies it to results/<result-name>.txt locally.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/env.sh"
sql="$1"; name="$2"; conn="${3:--S . -E}"; shift 3 || shift $#
vars=""
for kv in "$@"; do [ "$kv" = "--" ] && continue; vars="$vars -v $kv"; done
W="-W"; case "$conn" in *-y*) W="";; esac
b64=$(base64 < "$sql" | tr -d '\n')
tmp=$(mktemp -t runsql).ps1
cat > "$tmp" <<PS
\$ErrorActionPreference='Continue'
New-Item -ItemType Directory -Force C:\\lab\\results | Out-Null
\$f = "C:\\lab\\$name.sql"
[IO.File]::WriteAllBytes(\$f, [Convert]::FromBase64String('$b64'))
\$out = "C:\\lab\\results\\$name.txt"
cmd /c "sqlcmd $conn $W -s ""|"" -I -i ""\$f"" $vars > ""\$out"" 2>&1"
"EXIT=\$LASTEXITCODE"
PS
az vm run-command invoke -g "$RG" -n "$VM_NAME" --command-id RunPowerShellScript --scripts @"$tmp" --query "value[0].message" -o tsv
rm -f "$tmp"
"$here/fetch.sh" "C:\\lab\\results\\$name.txt" "$here/../results/$name.txt"
