#!/bin/sh

set -eu

setup_args=$1

cd /work/numpy

# Install Python requirements
if test -f requirements/build_requirements.txt; then
    pip install -r requirements/build_requirements.txt
    pip install -r requirements/ci_requirements.txt
    pip install -r requirements/test_requirements.txt
else
    python -m pip install --group build
    python -m pip install --group test-c-extending
    python -m pip install --group openblas64
fi

# Build/install numpy
python -m pip install . --no-build-isolation -C"setup-args=${setup_args}"

# Save a copy of the TSAN suppression list
cp tools/ci/tsan_suppressions.txt ../tsan_suppressions/numpy.txt

