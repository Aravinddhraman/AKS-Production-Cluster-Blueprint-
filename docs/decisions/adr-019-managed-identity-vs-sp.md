# ADR-019: Why Managed Identity vs Service Principal

**Status:** Accepted  
**Date:** 2026-07-01  
**Deciders:** Platform Engineering Team  

## Context

Azure resources require authentication. The two primary options are Service Principals (SP) with client secrets/certificates, and Managed Identities (system-assigned or user-assigned).

## Decision

All Azure authentication in this blueprint uses **Managed Identity** — specifically Workload Identity (OIDC federation) for AKS pods, and user-assigned Managed Identities for Azure resources.

## Rationale

### Workload Identity (OIDC Federation)

**Pros:**
- Zero secrets to manage — no credentials to rotate, leak, or expire
- Pods get short-lived tokens (1 hour) automatically via federated credentials
- Azure AD handles identity lifecycle — no SPN password expiration issues
- Audit trail in Azure AD logs
- Compliant with Zero Trust principles

**Cons:**
- Requires AKS with OIDC issuer enabled
- More complex initial setup (federated credential creation)
- Some tools still don't fully support workload identity

### Alternatives Considered

| Option | Why Not Chosen |
|--------|----------------|
| **Service Principal + Client Secret** | Credentials stored in Key Vault, but secrets can leak, expire unexpectedly, or be hardcoded. Requires rotation policies. Source of many cloud security incidents. |
| **Service Principal + Certificate** | Better than secrets (no password), but certificate management (renewal, rotation, storage) adds operational burden. |

## Consequences

- No service account keys stored in Kubernetes secrets
- CI/CD uses OIDC Workload Identity for ACR login (zero secrets in GitHub Actions)
- AKS nodes use managed identity for ACR pull
- Key Vault access via workload identity federation (ESO manages secrets)

## References

- [AKS Workload Identity Documentation](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
