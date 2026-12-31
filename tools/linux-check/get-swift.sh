#!/bin/bash
# Gets a Swift compiler for Linux from Docker Hub's official swift image (about 1 GB) without Docker.
# Usage: get-swift.sh <folder>. The compiler ends up in <folder>/usr/bin.
set -euo pipefail
OUT=${1:-/tmp/swift-linux}
R=https://registry-1.docker.io/v2/library/swift
mkdir -p "$OUT"
T=$(curl -fsS "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/swift:pull" | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
A='Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json'
D=$(curl -fsS -H "Authorization: Bearer $T" -H "$A" "$R/manifests/6.2-noble" | python3 -c 'import sys,json;print([m["digest"] for m in json.load(sys.stdin)["manifests"] if m["platform"]["architecture"]=="amd64"][0])')
B=$(curl -fsS -H "Authorization: Bearer $T" -H "$A" "$R/manifests/$D" | python3 -c 'import sys,json;print(max(json.load(sys.stdin)["layers"],key=lambda l:l["size"])["digest"])')
curl -fsSL -H "Authorization: Bearer $T" "$R/blobs/$B" -o "$OUT/layer.tgz"
echo "${B#sha256:}  $OUT/layer.tgz" | sha256sum -c -
tar xzf "$OUT/layer.tgz" -C "$OUT" --exclude='*lldb*' --exclude='*static*'
rm "$OUT/layer.tgz"
"$OUT/usr/bin/swiftc" --version
