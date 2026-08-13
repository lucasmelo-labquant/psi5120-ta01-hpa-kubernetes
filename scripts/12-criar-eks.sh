#!/usr/bin/env bash
set -euo pipefail

# A trava exige autorização explícita antes de iniciar cobrança na AWS.
export PATH="${HOME}/.local/bin:${PATH}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
CONFIG="${PROJECT_DIR}/eks/cluster.yaml"

if [[ "${ALLOW_AWS_CHARGES:-}" != "YES" ]]; then
  echo "Criação bloqueada. Após revisar custos, execute com:" >&2
  echo "ALLOW_AWS_CHARGES=YES scripts/12-criar-eks.sh" >&2
  exit 1
fi

"${SCRIPT_DIR}/11-validar-aws.sh"
eksctl create cluster -f "${CONFIG}"
aws eks update-kubeconfig --name psi5120-ta1-eks --region us-east-1
kubectl get nodes -o wide
