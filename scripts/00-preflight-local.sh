#!/usr/bin/env bash
set -euo pipefail

# Resolve a raiz a partir do próprio script para funcionar após copiar TA01.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

printf 'PSI5120 TA01 - preflight local\n\n'

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "Execute este script no Ubuntu nativo ou Ubuntu/WSL2." >&2
  exit 1
fi

for command_name in docker kubectl minikube curl; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "Comando obrigatório não encontrado: ${command_name}" >&2
    exit 1
  fi
done

if ! docker version >/dev/null 2>&1; then
  echo "Docker Engine inacessível." >&2
  echo "No WSL2, abra o Docker Desktop e habilite a integração com Ubuntu." >&2
  exit 1
fi

cpu_count="$(nproc)"
memory_kib="$(awk '/MemAvailable/ {print $2}' /proc/meminfo)"
if (( cpu_count < 2 )); then
  echo "São necessárias pelo menos 2 CPUs lógicas; detectadas: ${cpu_count}." >&2
  exit 1
fi
if (( memory_kib < 2097152 )); then
  echo "São necessários pelo menos 2 GiB disponíveis para o laboratório." >&2
  exit 1
fi

printf 'Projeto: %s\n' "${PROJECT_DIR}"
printf 'Contexto Kubernetes anterior: %s\n' \
  "$(kubectl config current-context 2>/dev/null || echo '<nenhum>')"
printf 'CPUs lógicas: %s\n' "${cpu_count}"
printf 'Memória disponível: %s MiB\n' "$((memory_kib / 1024))"
docker version --format 'Docker Client={{.Client.Version}} Server={{.Server.Version}}'
kubectl version --client
minikube version
printf '\nPreflight concluído.\n'
