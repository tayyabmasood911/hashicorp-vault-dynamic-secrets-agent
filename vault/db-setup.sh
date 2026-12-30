#!/usr/bin/env bash
# Example Vault setup script for Kubernetes auth and PostgreSQL dynamic credentials.
# Replace placeholder values and export VAULT_ADDR / VAULT_TOKEN / DB_ADMIN_PASSWORD before running.
set -euo pipefail

: "${VAULT_ADDR:?Set VAULT_ADDR (e.g. https://vault.example.com:8200)}"
: "${K8S_HOST:?Set K8S_HOST (e.g. https://kubernetes.default.svc:443)}"
: "${DB_HOST:=postgres.database.svc.cluster.local}"
: "${DB_NAME:=production_db}"
: "${DB_ADMIN_USER:=vault_admin}"
: "${DB_ADMIN_PASSWORD:?Set DB_ADMIN_PASSWORD before running}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/4] Writing database-readonly Vault policy..."
vault policy write database-readonly "${SCRIPT_DIR}/policy.hcl"

echo "[2/4] Configuring Kubernetes auth method..."
vault auth enable kubernetes 2>/dev/null || echo "kubernetes auth already enabled"
vault write auth/kubernetes/config \
  kubernetes_host="${K8S_HOST}"

vault write auth/kubernetes/role/app-role \
  bound_service_account_names=vault-auth-sa \
  bound_service_account_namespaces=default \
  policies=database-readonly \
  ttl=1h

echo "[3/4] Configuring PostgreSQL dynamic secrets engine..."
vault secrets enable database 2>/dev/null || echo "database secrets engine already enabled"
vault write database/config/production-postgres \
  plugin_name=postgresql-database-plugin \
  allowed_roles="readonly" \
  connection_url="postgresql://{{username}}:{{password}}@${DB_HOST}:5432/${DB_NAME}?sslmode=verify-full" \
  username="${DB_ADMIN_USER}" \
  password="${DB_ADMIN_PASSWORD}"

echo "[4/4] Creating readonly dynamic role..."
vault write database/roles/readonly \
  db_name=production-postgres \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
  revocation_statements="DROP ROLE IF EXISTS \"{{name}}\";" \
  default_ttl="1h" \
  max_ttl="24h"

echo "Done. Verify with: vault read database/creds/readonly"
