# Build container images for CPython, numpy, etc with sanitizer options enabled.

See BUILD.md for developer documentation.

## Recent changes

### 2026-12-30

- Add 3.15 stable images. The development images are now `3.16t-dev`.
- Upgrade default numpy version to 2.5.5 and scipy version to 1.18.1.

### 2026-12-23

- Enable `MI_TRACK_ASN` option for mimalloc, allow ASAN to track memory allocated by it.

### 2026-07-13

- Container images now use Ubuntu 26.04 and LLVM 21 (matching CPython CI).
- GIL-enabled (default build) cpython images are now available, in addition to the existing free-threaded builds.
- Numpy is now built from the most recent stable release rather than from the development branch. This should improve reliability for CI users.
- The cpython and numpy source trees are no longer included in the final images, significantly reducing image size.
- Removed 3.13 images. These should no longer be needed now that 3.14 is stable.
- Scipy images are no longer automatically built or published to GHCR. They can still be built locally using `build-tsan.sh` or by manually triggering the GitHub Actions workflow. The images were large and did not appear to be widely used.
- Old images have been cleared out, to free space.


## Available container images

Builds with [ThreadSanitizer](https://github.com/google/sanitizers/wiki/ThreadSanitizerCppManual)enabled. This is useful to detect data races in C and C++ code.

Free-threaded Python builds with TSAN enabled:

```
ghcr.io/nascheme/cpython-tsan:3.14t
ghcr.io/nascheme/cpython-tsan:3.15t
ghcr.io/nascheme/cpython-tsan:3.16t-dev
```

GIL-enabled Python builds with TSAN enabled:

```
ghcr.io/nascheme/cpython-tsan:3.14
ghcr.io/nascheme/cpython-tsan:3.15
```

Above free-threaded builds with numpy compiled with TSAN as well:

```
ghcr.io/nascheme/numpy-tsan:3.14t
ghcr.io/nascheme/numpy-tsan:3.15t
ghcr.io/nascheme/numpy-tsan:3.16t-dev
```

Builds with [AddressSanitizer](https://github.com/google/sanitizers/wiki/addresssanitizer)enabled. This is useful to find memory leaks in C and C++ code.

Free-threaded Python builds with ASAN enabled:

```
ghcr.io/nascheme/cpython-asan:3.14t
ghcr.io/nascheme/cpython-asan:3.15t
```

GIL-enabled Python builds with ASAN enabled:

```
ghcr.io/nascheme/cpython-asan:3.14
ghcr.io/nascheme/cpython-asan:3.15
```

Above free-threaded build with numpy compiled with ASAN as well:

```
ghcr.io/nascheme/numpy-asan:3.14t
ghcr.io/nascheme/numpy-asan:3.15t
```

These images are built with `-DMI_TRACK_ASAN=1` so that ASAN also tracks memory allocated by mimalloc, which free-threaded Python uses for its objects. Without it, ASAN only sees memory from the regular `malloc()`.

Some reports may be false positives. Free-threaded Python has lock-free reads that can briefly look at the reference count of a freed object, by design. A `use-after-poison` report with `_Py_TryIncRefShared` at the top of the stack is likely one of these.


## Image tags

Each image is tagged with the full Python version and a short minor-version alias. Free-threaded builds use "t" suffixed tags (e.g. `3.14.3t` / `3.14t`). GIL-enabled builds use plain version tags (e.g. `3.14.3` / `3.14`). The minor-version tag always points to the latest patch release.

The `3.16t-dev` images are re-built twice a week from CPython's development branch. The `3.14t` and `3.15t` images are rebuilt automatically when a new stable Python release is detected (checked weekly).

Numpy and scipy are built from the latest stable GitHub release (e.g. numpy v2.2.3, scipy v1.15.2). The library version is resolved automatically at build time unless overridden.


## Hints

### Running commands inside container

To open a command prompt inside the container, you can use the following command:

```
docker run -it --rm <image url> bash
```

If you want to open additional command prompts, you can use "exec", e.g.

```
docker exec -it <container ID> bash
```

The container ID is shown in the prompt as `root@<container ID>`. If you want changes you make inside the container to persist, you should remove the `--rm`command line argument. Note that you will need to remember to manually remove the container after you are finished with it.

Python is installed under `/work/.pyenv/versions`. The `python` command will already be in the path.

### Avoid ASLR issue with Linux when running TSAN builds

Depending on the version of Linux running on the container host, you may need to adjust some settings. To avoid ASLR interfering with the TSAN checking, the following config change on the docker host system may be required:

```
sudo sysctl vm.mmap_rnd_bits=28
```

Since this change reduces security, you likely want to revert to the default number of bits after running tests.

If ASLR is not disabled, you might see an error similar to the following:

```
root@b60155750c89:/work# python
ThreadSanitizer: CHECK failed: tsan_platform_linux.cpp:290 "((personality(old_personality | ADDR_NO_RANDOMIZE))) != ((-1))" (0xffffffffffffffff, 0xffffffffffffffff) (tid=13)
Segmentation fault (core dumped)
```

If you need to install packages using "apt", the list of packages needs to be updated first, e.g.

```
apt-get update && apt-get install <pkg name>
```

### Suppression lists

When running with TSAN, you will likely want to provide a list of suppressions. This silences warnings for functions known to be racy (typically not triggerable in practice) or for when TSAN generates a spurious warning. The list can be enabled with an environment variable like the following:

```
TSAN_OPTIONS="suppressions=<file>"
```

For CPython, the list of suppressions for the free-threaded build is stored in the source folder as `Tools/tsan/suppressions_free_threading.txt`. For numpy, the file is under is `tools/ci/tsan_suppressions.txt`. For convenience, these files are copied to the `/work/tsan_suppressions` folder of the image.

There is also an example script, `get_tsan_suppressions.py`, that will download the suppression list files and produce a combined list to stdout. Note that this script is simplistic and has hard-coded URLs for the suppression files. The version of the suppressions should match the version of the code being run.

### Running cpython tests

Example of running Python unit tests under ASAN:

```
export ASAN_OPTIONS=allocator_may_return_null=1:halt_on_error=1
python -m test 2>&1 | tee /work/out.txt
```

Example of running Python unit tests under TSAN:

```
cat tsan_suppressions/*.txt > ts.txt
export TSAN_OPTIONS="suppressions=$(pwd)/ts.txt"
python -m test --tsan 2>&1 | tee /work/out_tsan.txt
```

### Running numpy tests

Example of running unit tests under ASAN:

```
export ASAN_OPTIONS=allocator_may_return_null=1:halt_on_error=1
cd /work/.pyenv/versions/*/lib/*/site-packages/numpy
pytest 2>&1 | tee /work/out_asan.txt
```

### Running scipy tests

Scipy images are not automatically built but can be built locally using the `build-tsan.sh` script or by manually triggering the GitHub Actions workflow.

Example of running a single test with pytest:

```
export TSAN_OPTIONS=allocator_may_return_null=1:halt_on_error=1
cd /work/.pyenv/versions/*/lib/*/site-packages/scipy
PYTHON_GIL=0 pytest -v -s optimize/tests/test_minpack.py::TestFSolve::test_concurrent_no_gradient
```
