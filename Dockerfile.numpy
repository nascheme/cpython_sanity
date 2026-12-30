ARG base_image=cpython-tsan
# Default is a known-good tag for local builds. CI overrides this.
ARG numpy_version=v2.5.5

##############################################################################
# Temporary build image
##############################################################################
FROM $base_image AS build

ARG numpy_version
ARG setup_args="-Db_sanitize=thread"

# Checkout numpy source code at specific release
RUN git clone --branch $numpy_version --single-branch --depth=1 \
    --no-tags --shallow-submodules \
    https://github.com/numpy/numpy $WORK/numpy

WORKDIR $WORK/numpy

# Checkout submodules
RUN git submodule update --init

# This warning is just noise, disable.
ARG PIP_ROOT_USER_ACTION=ignore

ARG TSAN_OPTIONS="report_bugs=0 exitcode=0"
ARG ASAN_OPTIONS="detect_leaks=0 exitcode=0"

ADD install-numpy.sh /
RUN --mount=type=cache,target=/root/.cache \
    sh /install-numpy.sh "${setup_args}"

# clean unwanted files from image
ADD clean-image.sh /
RUN sh /clean-image.sh && rm -rf $WORK/numpy

##############################################################################
# Final image
##############################################################################
FROM $base_image

COPY --from=build /work /work
