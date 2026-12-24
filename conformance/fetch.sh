#!/bin/bash
# Copyright 2026 The diamondback contributors
# SPDX-License-Identifier: Apache-2.0

# Puts the files that are too large for this repository in FOLDER, each checked against its SHA-256:
#
#   conformance/fetch.sh FOLDER

set -euo pipefail
[ $# = 1 ] || { echo "usage: $0 FOLDER" >&2; exit 2; }
mkdir -p "$1"
cd "$1"

# fetch FILE SHA256 URL: a file that is there already is checked and kept.
fetch() {
  if [ ! -f "$1" ]; then
    curl --fail --silent --show-error --location --output "$1.part" "$3"
    echo "$2  $1.part" | sha256sum --check --quiet
    mv "$1.part" "$1"
  fi
  echo "$2  $1" | sha256sum --check --quiet
}

unicode=https://www.unicode.org/Public/17.0.0/ucd
fetch UnicodeData.txt 2e1efc1dcb59c575eedf5ccae60f95229f706ee6d031835247d843c11d96470c "$unicode/UnicodeData.txt"
fetch DerivedCoreProperties.txt 24c7fed1195c482faaefd5c1e7eb821c5ee1fb6de07ecdbaa64b56a99da22c08 "$unicode/DerivedCoreProperties.txt"
