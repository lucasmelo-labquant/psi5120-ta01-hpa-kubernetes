#!/usr/bin/env bash
set -euo pipefail

# Exclui o namespace e o cluster, aguardando a conclusão para expor falhas.
export PATH="${HOME}/.local/bin:${PATH}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
CONFIG="${PROJECT_DIR}/eks/cluster.yaml"
context="$(kubectl config current-context 2>/dev/null || true)"

if [[ "${context}" == *":cluster/psi5120-ta1-eks" ]]; then
  kubectl delete namespace psi5120-ta1 --ignore-not-found --wait=true
fi
eksctl delete cluster -f "${CONFIG}" --wait
"${SCRIPT_DIR}/16-auditar-limpeza-aws.sh"
