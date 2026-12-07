#!/usr/bin/env bash
set -euo pipefail
config=$1 cxx=$2 source=$3 output=$4
# The plugin executes inside the build host's Clang.
extra=()
if [[ $(uname -s) == Darwin ]]; then extra=(-undefined dynamic_lookup); fi
"$cxx" -shared -fPIC $("$config" --cxxflags) "$source" -o "$output" \
  $("$config" --ldflags --libs core passes --system-libs) "${extra[@]}"
