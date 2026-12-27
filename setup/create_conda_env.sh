#!/bin/bash

# Script to create a new Conda environment with the latest Python version
# status: not tested
# published by: Deepak Raj
# published on: 2024-08-28

# No "set -u": conda's own shell code uses unset variables
set -eo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo "Usage: $0 <env_name> [python_version]"
    exit 1
fi

ENV_NAME="$1"
PYTHON_SPEC="python${2:+=$2}"

# Use conda from PATH, otherwise look in the usual install locations
CONDA=$(type -P conda || true)
if [ -z "$CONDA" ]; then
    for base in "$HOME"/{miniconda3,anaconda3,miniforge3} /opt/{miniconda3,anaconda3,conda}; do
        if [ -x "$base/bin/conda" ]; then
            CONDA="$base/bin/conda"
            break
        fi
    done
fi

if [ -z "$CONDA" ]; then
    echo "Conda was not found. Run install_miniconda.sh first." >&2
    exit 1
fi
echo "Using $CONDA"

if "$CONDA" run -n "$ENV_NAME" true >/dev/null 2>&1; then
    echo "Conda environment '$ENV_NAME' already exists." >&2
    exit 1
fi

# With no version given, conda picks the newest Python it can install
echo "Creating Conda environment '$ENV_NAME' with $PYTHON_SPEC..."
"$CONDA" create -y -n "$ENV_NAME" "$PYTHON_SPEC"

echo "Conda environment '$ENV_NAME' created with $("$CONDA" run -n "$ENV_NAME" python --version)."
echo "To activate it, use:"
echo "conda activate $ENV_NAME"
