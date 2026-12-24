#!/bin/bash
# Copyright 2026 The diamondback contributors
# SPDX-License-Identifier: Apache-2.0

# Checks that src/table.rt is what table/ makes of Unicode's files, and that diamondback answers Test262's syntax cases as they say.
#
#   conformance/run.sh           fails if one of these does not hold
#   conformance/run.sh --table   writes src/table.rt anew

set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
[ $# = 0 ] || [ "$*" = --table ] || { echo "usage: $0 [--table]" >&2; exit 2; }
./fetch.sh .fetched
made=$(mktemp)
trap 'rm -f "$made"' EXIT
../tools/bazel.sh build //table
bazel-bin/table/table .fetched > "$made"
if [ "$*" = --table ]; then
  cat "$made" > ../src/table.rt
  exit
fi
cmp "$made" ../src/table.rt || { echo "error: src/table.rt is not what table/ makes of Unicode's files" >&2; exit 1; }
../tools/bazel.sh build //:conformance
bazel-bin/conformance .fetched/test262
