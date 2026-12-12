#!/usr/bin/env bash
# Downloads the pinned npm tarballs, verifies their sha512 integrity and unpacks them.
# Usage: Spike/Engine/fetch-packages.sh <dest dir>
set -euo pipefail
dest=${1:?usage: fetch-packages.sh <dest dir>}
mkdir -p "$dest"
while read -r name version integrity; do
  tarball="$dest/$name.tgz"
  curl -fsSL "https://registry.npmjs.org/$name/-/$name-$version.tgz" -o "$tarball"
  actual="sha512-$(openssl dgst -sha512 -binary "$tarball" | base64 | tr -d '\n')"
  if [ "$actual" != "$integrity" ]; then
    echo "integrity mismatch for $name@$version" >&2
    exit 1
  fi
  rm -rf "${dest:?}/$name"
  mkdir -p "$dest/$name"
  tar -xzf "$tarball" -C "$dest/$name" --strip-components=1
  echo "$name@$version verified"
done <<'PINS'
vega 6.4.0 sha512-rHXCq2LpEWCLMjXBEj7hocY9G0/i5TGYRayGGSj06VTF4+l2IG2Z7oeZKCjWbUh/7hTE/mVhbaOPB72wCElh6g==
vega-lite 6.5.0 sha512-fMXF6s0MrIg0UTWnLIfeFtgSLzVhyzSKobzGrh5rhS+mL6FOYFG3m7ouJ4U23gj65EK+gl9FIIT5w7wLNaAzkA==
vega-interpreter 2.3.2 sha512-JDAoi3taFcCDLujZG84TNNUXdkAZ5WsSHssx8lWVYaxb9Slsjk7v7PtRIYXpSlUwLaKGRBqoJ9KDs36Z0eMEIw==
PINS
