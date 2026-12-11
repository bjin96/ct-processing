FROM ghcr.io/astral-sh/uv:python3.12-trixie-slim AS builder
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy

ENV UV_NO_DEV=1

ENV UV_PYTHON_DOWNLOADS=0

WORKDIR /app
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --locked --no-install-project
COPY . /app
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked


# Install FSL FLIRT
FROM condaforge/miniforge3:latest AS fsl
RUN conda create -y -p /opt/fsl \
        -c https://fsl.fmrib.ox.ac.uk/fsldownloads/fslconda/public/ -c conda-forge \
        fsl-flirt \
    && conda clean -afy


# Install dcm2niix
FROM debian:trixie-slim AS dcm2niix
ARG DCM2NIIX_VERSION=1.0.20250506
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && curl -fsSL -o /tmp/dcm2niix.zip \
       https://github.com/rordenlab/dcm2niix/releases/download/v${DCM2NIIX_VERSION}/dcm2niix_lnx.zip \
    && unzip /tmp/dcm2niix.zip -d /usr/local/bin \
    && chmod +x /usr/local/bin/dcm2niix


FROM python:3.12-slim-trixie

RUN groupadd --system --gid 999 nonroot \
 && useradd --system --gid 999 --uid 999 --create-home nonroot

# Copy FSL FLIRT and dcm2niix
COPY --from=fsl /opt/fsl /opt/fsl
COPY --from=dcm2niix /usr/local/bin/dcm2niix /usr/local/bin/dcm2niix

# Copy the application from the builder
COPY --from=builder --chown=nonroot:nonroot /app /app

# FSL environment
ENV FSLDIR=/opt/fsl \
    FSLOUTPUTTYPE=NIFTI_GZ

ENV PATH="/app/.venv/bin:$PATH:/opt/fsl/bin"

ENV PYTHONUNBUFFERED=1

USER nonroot

WORKDIR /app

# Run ct-processing by default
ENTRYPOINT ["ct-processing"]
