#!/bin/bash
# Builds drm_mipgen (Linux, native) next to this script. Needs g++ with C++17.
# The Windows build is build.bat (64-bit MSVC); this is the same source.
set -euo pipefail
cd "$(dirname "$0")"
"${CXX:-g++}" -std=c++17 -O2 -pthread -Wall -o drm_mipgen drm_mipgen.cpp
echo "built $(pwd)/drm_mipgen"
