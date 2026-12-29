FROM ghcr.io/astral-sh/uv:0.14.0@sha256:63f073253f2826c7776cfd6072c08003422c4ada0ed87c7edc734ad2358f2c7f AS uv-source

# ---------------------------------------------------------------- rootfs stage
# UBI micro has no package manager. dnf of the full UBI image upgrades it and adds what the service needs:
# the rpm database lists every package, and dnf and rpm stay out of the runtime. useradd comes from the full
# image too. UBI has glibc, so the pre-compiled wheels work.
FROM registry.access.redhat.com/ubi10/ubi-micro:10.3-1797495513@sha256:1521ee33ad17174d49e378027232eaf0ca114288e4db3a1d9e6a1a73febfd805 AS micro
FROM registry.access.redhat.com/ubi10/ubi:10.3-1797916092@sha256:ed981255cbea5a1bab30f599846805f28e16c15eb56a8c3d780978cf2fa0c552 AS rootfs
COPY --from=micro / /rootfs
# Add the system packages of the service to this list
# hadolint ignore=DL3041
RUN dnf --assumeyes --installroot=/rootfs --releasever=10 --nodocs upgrade && \
    dnf --assumeyes --installroot=/rootfs --releasever=10 --setopt=install_weak_deps=0 --nodocs install \
        ca-certificates \
        libstdc++ && \
    dnf --installroot=/rootfs clean all && \
    rm -rf /rootfs/var/cache/dnf /rootfs/var/log/dnf* && \
    useradd --root /rootfs --uid 1000 --user-group --create-home --shell /bin/bash appuser

# ---------------------------------------------------------------- python stage
# Python and the venv are installed at the paths the runtime uses.
FROM registry.access.redhat.com/ubi10/ubi:10.3-1797916092@sha256:ed981255cbea5a1bab30f599846805f28e16c15eb56a8c3d780978cf2fa0c552 AS python
COPY --from=uv-source /uv /usr/local/bin/uv
WORKDIR /app
COPY .tool-versions pyproject.toml uv.lock ./
# Python version from .tool-versions. pip comes with it, and nothing in the image uses it.
ENV UV_PYTHON_INSTALL_DIR=/opt/python
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN PYTHON_VERSION=$(awk '/^python / {print $2}' .tool-versions) && \
    uv python install --no-cache "${PYTHON_VERSION}" && \
    rm -rf /opt/python/*/lib/python3.*/site-packages/pip* /opt/python/*/lib/python3.*/ensurepip/_bundled /opt/python/*/bin/pip*
# The stage has no compiler: a C extension without a wheel for this Python fails the build.
# --compile-bytecode: the service user cannot write to the venv, so Python could not cache the bytecode later.
RUN uv sync --locked --no-dev --no-cache --compile-bytecode

# --------------------------------------------------------------- runtime stage
FROM scratch
COPY --from=rootfs /rootfs /
LABEL maintainer="SBB Polarion Team <polarion-opensource@sbb.ch>"

# DO NOT CHANGE APP_IMAGE_VERSION --> It is controlled by the pipeline
ARG APP_IMAGE_VERSION=0.0.0

WORKDIR /app

# Owned by root. uv installs both readable for every user, so the service user needs no chmod.
COPY --from=python /opt/python /opt/python
COPY --from=python /app/.venv /app/.venv
COPY ./app/ /app/app/

ENV PATH="/app/.venv/bin:${PATH}"

# uid and gid of appuser
USER 1000:1000

ENTRYPOINT [ "python", "-m", "app.app" ]
