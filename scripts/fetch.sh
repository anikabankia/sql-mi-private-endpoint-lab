#!/usr/bin/env bash
# Usage: fetch.sh <windows-path> <local-path>   (pulls a file from the VM via run-command in gzip+base64 chunks)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/env.sh"
src="$1"; dst="$2"; chunk=2800; i=0; acc=""
while :; do
  tmp=$(mktemp -t fetch).ps1
  cat > "$tmp" <<PS
\$b=[IO.File]::ReadAllBytes('$src'); \$ms=New-Object IO.MemoryStream; \$gz=New-Object IO.Compression.GZipStream(\$ms,[IO.Compression.CompressionMode]::Compress); \$gz.Write(\$b,0,\$b.Length); \$gz.Close(); \$s=[Convert]::ToBase64String(\$ms.ToArray())
\$start=$i*$chunk; if (\$start -ge \$s.Length) { 'EOF' } else { \$len=[Math]::Min($chunk, \$s.Length-\$start); 'DATA:' + \$s.Substring(\$start,\$len) + ':' + \$s.Length }
PS
  out=$(az vm run-command invoke -g "$RG" -n "$VM_NAME" --command-id RunPowerShellScript --scripts @"$tmp" --query "value[0].message" -o tsv | tr -d '\r' | grep -E '^(DATA:|EOF)' | head -1)
  rm -f "$tmp"
  [ "${out:0:3}" = "EOF" ] && break
  part=${out#DATA:}; total=${part##*:}; part=${part%:*}
  acc="$acc$part"; i=$((i+1))
  [ ${#acc} -ge "$total" ] && break
done
printf '%s' "$acc" | base64 -d | gunzip > "$dst"
echo "fetched $(wc -c < "$dst") bytes -> $dst"
