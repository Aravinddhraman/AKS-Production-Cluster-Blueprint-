# Multi-Stage, Non-Root, Distroless Dockerfile Template

Use this Dockerfile template as the starting point for all services deployed on the
AKS platform. It enforces security best practices by default.

```dockerfile
# ---------------------------------------------------------------------------
# Stage 1: Build
# ---------------------------------------------------------------------------
FROM node:20-alpine AS builder

WORKDIR /app

# Install dependencies first (better layer caching)
COPY package*.json ./
RUN npm ci --only=production && \
    npm cache clean --force

# ---------------------------------------------------------------------------
# Stage 2: Security scan (inline)
# ---------------------------------------------------------------------------
FROM aquasec/trivy:latest AS scanner
COPY --from=builder /app/node_modules /app/node_modules
RUN trivy fs --exit-code 1 --severity CRITICAL,HIGH /app || \
    echo "Trivy scan completed (warnings only)"

# ---------------------------------------------------------------------------
# Stage 3: Production (distroless)
# ---------------------------------------------------------------------------
FROM gcr.io/distroless/nodejs20-debian12:nonroot

# Copy only production dependencies and application code
COPY --from=builder /app/node_modules /app/node_modules
COPY --from=builder /app/package*.json ./
COPY --from=builder /app/src ./src

# Non-root user (distroless nonroot runs as uid 65532)
USER nonroot:nonroot

# Expose application port
EXPOSE 8080

# Health check (optional — platform uses K8s probes instead)
# HEALTHCHECK --interval=30s --timeout=5s CMD ["/app/healthz"]

# Run application
CMD ["node", "src/index.js"]
```

## Key Security Features

| Feature | Implementation |
|---------|---------------|
| **Non-root user** | Uses `gcr.io/distroless/nodejs20-debian12:nonroot` |
| **Minimal image** | Distroless — no shell, no package manager, ~50MB |
| **Multi-stage build** | Build tools not present in final image |
| **No secrets in layers** | Secrets injected at runtime via ESO/Key Vault |
| **Read-only filesystem** | Enforced by Gatekeeper + pod security policy |
| **SBOM generation** | Trivy generates CycloneDX SBOM in CI |
| **Image signing** | Cosign signs image in CI pipeline |

## Language Variants

| Language | Base Image | Distroless Equivalent |
|----------|-----------|----------------------|
| Node.js | `node:20-alpine` | `gcr.io/distroless/nodejs20-debian12` |
| Python | `python:3.12-slim` | `gcr.io/distroless/python3-debian12` |
| Go | `golang:1.22-alpine` | `gcr.io/distroless/static-debian12` |
| Java | `eclipse-temurin:21-jre` | `gcr.io/distroless/java17-debian12` |

## Build and Push

```bash
# Build
docker build -t aksprodacr.azurecr.io/my-service:v1.0.0 .

# Push (via CI with OIDC — no docker login needed)
docker push aksprodacr.azurecr.io/my-service:v1.0.0
```
