# Build stage - statically linked binary via musl-cross
# Supports linux/amd64 (x86_64) and linux/arm64 (aarch64)
# The builder runs on the host platform and cross-compiles, avoiding slow QEMU emulation
ARG TARGETARCH
FROM --platform=$BUILDPLATFORM ghcr.io/rust-cross/rust-musl-cross:x86_64-musl AS builder-amd64
ENV TARGET_ARCH=x86_64

FROM --platform=$BUILDPLATFORM ghcr.io/rust-cross/rust-musl-cross:aarch64-musl AS builder-arm64
ENV TARGET_ARCH=aarch64

FROM builder-${TARGETARCH} AS builder
WORKDIR /home/rust/src

# Copy manifest files first for dependency caching
COPY Cargo.toml Cargo.lock ./
# main.rs has to exist so we just touch it, gets overridden when we add src
RUN mkdir -p src && touch src/main.rs
RUN cargo fetch --locked

# Copy source code last (changes frequently, invalidates cache less often)
COPY src/ ./src/
COPY ui/ ./ui/

# Build static binary (target is pre-configured in the image)
RUN cargo build --release --locked

# Strip binary to reduce size, and move it to an architecture-independent path
RUN musl-strip target/${TARGET_ARCH}-unknown-linux-musl/release/done-mock \
    && mv target/${TARGET_ARCH}-unknown-linux-musl/release/done-mock ./done-mock

# Production stage - static distroless (no C standard library needed)
FROM gcr.io/distroless/static-debian13:nonroot
WORKDIR /app
COPY --chown=nonroot:nonroot --from=builder /home/rust/src/done-mock ./done-mock
COPY --chown=nonroot:nonroot --from=builder /home/rust/src/ui ./ui
EXPOSE 8000
ENTRYPOINT ["./done-mock"]
