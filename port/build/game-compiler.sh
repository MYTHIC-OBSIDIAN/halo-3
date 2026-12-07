#!/usr/bin/env bash
# CMake's compiler launcher receives the replacement and then the NDK driver.
# Keep the generated compiler arguments and depfile paths intact.
set -euo pipefail
compiler=$1
shift 2
exec "$compiler" "$@"
