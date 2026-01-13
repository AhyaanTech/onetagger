FROM node:20-slim AS frontend

WORKDIR /app/client

RUN npm install -g pnpm

# Copy package.json
COPY client/package.json ./

# Install dependencies
RUN pnpm install

# Copy source
COPY client .

# Build
RUN pnpm run build

# --- Backend Stage ---
FROM rust:1.84-slim-bookworm AS backend

WORKDIR /app

# Install build dependencies
# Note: libwebkit2gtk-4.1-dev is required for linking even in server mode due to wry/tao dependencies
RUN apt-get update && apt-get install -y \
    pkg-config \
    libasound2-dev \
    libssl-dev \
    libwebkit2gtk-4.1-dev \
    build-essential \
    curl \
    wget \
    git \
    && rm -rf /var/lib/apt/lists/*

# Copy workspace files
COPY Cargo.toml Cargo.lock ./
COPY crates ./crates

# Copy built frontend assets
# onetagger-ui expects ../../client/dist relative to its manifest
COPY --from=frontend /app/client/dist ./client/dist

# Build release binary
RUN cargo build --release --bin onetagger

# --- Runtime Stage ---
FROM debian:bookworm-slim AS runtime

WORKDIR /app

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    libasound2 \
    libwebkit2gtk-4.1-0 \
    libssl3 \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copy binary
COPY --from=backend /app/target/release/onetagger ./onetagger

# Environment variables
ENV PORT=3000
ENV RUST_LOG=info

# Expose port
EXPOSE 3000

# Run in server mode
CMD ["./onetagger", "--server", "--expose"]
