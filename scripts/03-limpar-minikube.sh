#!/usr/bin/env bash
set -euo pipefail

# Remove somente o perfil e os objetos que pertencem a este trabalho.
PROFILE="psi5120-ta1"
NAMESPACE="psi5120-ta1"

if ! minikube status -p "${PROFILE}" >/dev/null 2>&1; then
  echo "O perfil ${PROFILE} já está ausente ou parado."
  minikube delete -p "${PROFILE}" 2>/dev/null || true
  exit 0
fi

kubectl config use-context "${PROFILE}"
if [[ "$(kubectl config current-context)" != "${PROFILE}" ]]; then
  echo "A limpeza foi interrompida porque o contexto esperado não está ativo." >&2
  exit 1
fi

kubectl delete namespace "${NAMESPACE}" --ignore-not-found --wait=true
minikube stop -p "${PROFILE}"
minikube delete -p "${PROFILE}"
echo "Perfil local removido: ${PROFILE}"
