#!/bin/bash

# Script for cythonizing a project
# status: tested
# published by: Deepak Raj
# published on: 2026-01-16
#
# Run it from the project root. Python files are compiled to shared objects in
# ./build and every other file is copied next to them.
# List files to copy uncompiled (one relative path per line, for example your
# main.py) in .exclude_files.
#
# Usage: bash cythonize_project.sh [--clean]
#   --clean  Delete ./build first, so files you removed do not linger there
# Set PYTHON=/path/to/python to build for another interpreter.

set -euo pipefail

readonly BUILD_DIR="$PWD/build"
readonly PYTHON="${PYTHON:-python3}"

# ---------- Logging Utilities ----------
log() { echo -e "\033[1;34m[INFO]\033[0m $*"; }
error() { echo -e "\033[1;31m[ERROR]\033[0m $*" >&2; }

case "${1:-}" in
    "") ;;
    --clean)
        log "Removing $BUILD_DIR..."
        rm -rf "$BUILD_DIR"
        ;;
    *)
        echo "Usage: $0 [--clean]" >&2
        exit 1
        ;;
esac

# ---------- Requirements ----------
if ! command -v gcc >/dev/null; then
    error "gcc is not installed. Install it with your package manager (build-essential on Debian/Ubuntu)"
    exit 1
fi
if ! "$PYTHON" -c "import Cython" 2>/dev/null; then
    error "Cython is not installed for $PYTHON. Try: $PYTHON -m pip install cython"
    exit 1
fi
INCLUDE_DIR=$("$PYTHON" -c "import sysconfig; print(sysconfig.get_path('include'))")
if [[ ! -f "$INCLUDE_DIR/Python.h" ]]; then
    error "Python.h was not found in $INCLUDE_DIR. Install python3-dev (Debian/Ubuntu) or python3-devel (Fedora/RHEL)"
    exit 1
fi
readonly INCLUDE_DIR

# ---------- File Selection ----------
EXCLUDE_FILES=()
if [[ -f .exclude_files ]]; then
    mapfile -t EXCLUDE_FILES < .exclude_files
fi

is_excluded() {
    local excluded
    for excluded in "${EXCLUDE_FILES[@]}"; do
        [[ "$1" == "$excluded" ]] && return 0
    done
    return 1
}

# find_files <find tests...>: skips the build output, git data, caches and
# virtual environments, whatever those are called
find_files() {
    find . \( -path ./build -o -name .git -o -name __pycache__ \
        -o -type d \( -name 'venv*' -o -name '.venv*' -o -exec test -e '{}/pyvenv.cfg' \; \) \) \
        -prune -o -type f "$@" -print0
}

# Intermediate C files go to a temporary directory, never into the source tree
C_DIR=$(mktemp -d)
trap 'rm -rf "$C_DIR"' EXIT

# ---------- Python Compilation ----------
FAILED=()
compile_python_files() {
    local py_file rel_path target c_file
    log "Converting Python files to shared objects..."
    while IFS= read -r -d '' py_file; do
        rel_path="${py_file#./}"
        target="$BUILD_DIR/$rel_path"
        mkdir -p "$(dirname "$target")"

        if is_excluded "$rel_path"; then
            log "Excluded: $rel_path"
            cp -p "$py_file" "$target"
            continue
        fi

        log "Compiling: $rel_path"
        c_file="$C_DIR/module.c"
        if ! "$PYTHON" -m cython -3 "$py_file" -o "$c_file" ||
            ! gcc -shared -fPIC -O2 -I"$INCLUDE_DIR" -o "${target%.py}.so" "$c_file"; then
            error "Failed to compile $rel_path"
            FAILED+=("$rel_path")
        fi
    done < <(find_files -name '*.py')
}

# ---------- Copy Static Assets ----------
copy_other_files() {
    local file target
    log "Copying non-Python files..."
    while IFS= read -r -d '' file; do
        target="$BUILD_DIR/${file#./}"
        mkdir -p "$(dirname "$target")"
        cp -p "$file" "$target"
    done < <(find_files ! -name '*.py' ! -name '*.c')
}

# ---------- Execution ----------
log "🚀 Build started from current directory..."
mkdir -p "$BUILD_DIR"
compile_python_files
copy_other_files

if [[ ${#FAILED[@]} -gt 0 ]]; then
    error "❌ ${#FAILED[@]} file(s) could not be compiled and are missing from the build:"
    printf '  %s\n' "${FAILED[@]}" >&2
    exit 1
fi
log "✅ Build completed in $SECONDS seconds"
log "🎉 Compiled project is in: $BUILD_DIR"
