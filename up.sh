#!/usr/bin/env bash
# Starts the local resources and seeds Vault for the given microservices.
#
# Brings up resources/docker-compose.yaml, waits until Vault, Mongo, RabbitMQ and Redis report healthy, and runs
# tools/vault/config-vault.sh of every microservice folder passed as an argument.
#
# Vault runs in dev mode and keeps everything in memory: run this script again after restarting Docker.
#
# Usage: ./up.sh [--sonar] [microservice-folder ...]
#   ./up.sh ../CodeDesignPlus.Net.Microservice.Catalogs

set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
compose="$root/resources/docker-compose.yaml"
profile=()
microservices=()

for arg in "$@"; do
  case "$arg" in
    --sonar) profile=(--profile sonar) ;;
    *) microservices+=("$arg") ;;
  esac
done

for command in docker vault; do
  if ! command -v "$command" > /dev/null; then
    echo "'$command' is not installed or not in the PATH. Run install-tools.sh first." >&2
    exit 1
  fi
done

echo "Starting the local resources..."
docker compose -f "$compose" "${profile[@]}" up -d --wait --wait-timeout 300

export VAULT_ADDR="http://localhost:8200"
export VAULT_TOKEN="root"

for path in "${microservices[@]}"; do
  script="$path/tools/vault/config-vault.sh"

  if [ ! -f "$script" ]; then
    echo "'$path' has no tools/vault/config-vault.sh." >&2
    exit 1
  fi

  echo "Seeding Vault for $(basename "$(cd "$path" && pwd)")..."
  bash "$script"
done

cat <<'EOF'

Ready:
  Vault         http://localhost:8200  (token: root)
  RabbitMQ      amqp://localhost:5672  UI http://localhost:15672  (admin / password)
  Mongo         mongodb://admin:password@localhost:27017
  Redis         localhost:6379
  OTLP          http://localhost:4317 (gRPC)  http://localhost:4318 (HTTP)
  Grafana       http://localhost:3000
  RedisInsight  http://localhost:5540
EOF
