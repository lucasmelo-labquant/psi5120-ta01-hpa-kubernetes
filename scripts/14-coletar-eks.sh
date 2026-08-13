#!/usr/bin/env bash
set -euo pipefail

# Reutiliza exatamente a mesma coleta para manter comparabilidade.
export PATH="${HOME}/.local/bin:${PATH}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
context="$(kubectl config current-context)"
if [[ "${context}" != *":cluster/psi5120-ta1-eks" ]]; then
  echo "O contexto ativo não corresponde ao cluster psi5120-ta1-eks." >&2
  exit 1
fi
TARGET=eks EXPECTED_CONTEXT="${context}" "${SCRIPT_DIR}/02-coletar-experimento.sh"
