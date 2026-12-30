# Least-privilege Vault policy for applications reading dynamic PostgreSQL credentials.
path "database/creds/readonly" {
  capabilities = ["read"]
}

path "sys/leases/renew" {
  capabilities = ["update"]
}

path "sys/leases/revoke" {
  capabilities = ["update"]
}
