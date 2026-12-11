#!/usr/bin/env bash
set -euo pipefail

version=${1:?Pass the Fluent Bit version}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"

cat > smoke.lua <<'EOF'
function smoke(tag, timestamp, record)
    record["message"] = "luajit-smoke"
    return 1, timestamp, record
end
EOF

for suffix in static static-luajit; do
    archive="fluent-bit-$version-linux-x86_64-$suffix.tar.gz"
    (
        cd /artifacts
        sha256sum --check "$archive.sha256"
        sha512sum --check "$archive.sha512"
    )
    tar -xzf "/artifacts/$archive"
    binary=./fluent-bit-linux-x86_64/fluent-bit
    version_output=$("$binary" --version)
    printf '%s\n' "$version_output"
    grep -xF "Fluent Bit v$version" <<< "$version_output"

    args=()
    expected=static-smoke
    if [[ $suffix == static-luajit ]]; then
        args=(-F lua -m '*' -p "script=$work/smoke.lua" -p call=smoke)
        expected=luajit-smoke
    fi
    status=0
    timeout --foreground --kill-after=5s 8s "$binary" -q -f 1 -i dummy -p 'dummy={"message":"static-smoke"}' \
        -p samples=1 "${args[@]}" -o stdout > smoke.log 2>&1 || status=$?
    cat smoke.log
    [[ $status == 124 ]]
    grep -F "\"$expected\"" smoke.log
done
