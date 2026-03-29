# --- Stage 1: Build ---
FROM golang:1.24-alpine AS builder
# Install git since it's required to fetch the code
RUN apk add --no-cache git
# Set the working directory
WORKDIR /app
# Clone the repository
RUN git clone https://github.com/mowley-bob/pia-wg-config.git . && \
    git clone https://github.com/mowley-bob/manual-connections.git

# Cache dependencies by downloading them first
RUN go mod download
# Build the binary
# CGO_ENABLED=0 ensures a static binary that runs anywhere
RUN CGO_ENABLED=0 GOOS=linux go build -o pia-wg-config . && go test -v ./...

FROM archlinux:base-devel
# Update and install runtime dependencies
# wireguard-tools is usually needed for the configs this tool generates
RUN pacman -Syu --noconfirm && \
    pacman -S --noconfirm wireguard-tools ca-certificates jq && \
    pacman -Scc --noconfirm

WORKDIR /usr/local/bin
# Copy the compiled binary from the builder stage
COPY --from=builder /app/pia-wg-config .
COPY --from=builder /app/manual-connections/port_forwarding.sh .
COPY --from=builder /app/manual-connections/ca.rsa.4096.crt .
COPY pia-wg-template.conf .
COPY entrypoint.sh /
# Ensure it's executable
RUN chmod +x /usr/local/bin/pia-wg-config
ENTRYPOINT [ "/entrypoint.sh" ]
# Switch back to a standard working directory
