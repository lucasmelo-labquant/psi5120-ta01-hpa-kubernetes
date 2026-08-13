#!/usr/bin/env bash
set -euo pipefail

# Prepara Metrics Server e o estado inicial no cluster EKS já criado.
export PATH="${HOME}/.local/bin:${PATH}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
NAMESPACE="psi5120-ta1"
EVIDENCE_DIR="${PROJECT_DIR}/evidencias/eks"
context="$(kubectl config current-context)"

if [[ "${context}" != *":cluster/psi5120-ta1-eks" ]]; then
  echo "O contexto ativo não corresponde ao cluster psi5120-ta1-eks." >&2
  exit 1
fi

mkdir -p "${EVIDENCE_DIR}"
kubectl apply -f \
  https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl rollout status deployment/metrics-server -n kube-system --timeout=240s
kubectl apply -f "${PROJECT_DIR}/manifests/00-namespace.yaml"
kubectl apply -f "${PROJECT_DIR}/manifests/01-aplicacao.yaml"
kubectl apply -f "${PROJECT_DIR}/manifests/02-hpa.yaml"
kubectl rollout status deployment/php-apache -n "${NAMESPACE}" --timeout=240s

for attempt in {1..36}; do
  if kubectl top pods -n "${NAMESPACE}" >/dev/null 2>&1; then break; fi
  if (( attempt == 36 )); then
    echo "Metrics Server não forneceu métricas dentro do tempo esperado." >&2
    exit 1
  fi
  sleep 5
done


# Aguarda também o ciclo do HPA para não registrar <unknown> como estado inicial.
for attempt in {1..36}; do
  hpa_cpu="$(kubectl get hpa php-apache -n "${NAMESPACE}" \
    -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' \
    2>/dev/null || true)"
  if [[ "${hpa_cpu}" =~ ^[0-9]+$ ]]; then break; fi
  if (( attempt == 36 )); then
    echo "O HPA não recebeu uma métrica de CPU dentro do tempo esperado." >&2
    exit 1
  fi
  sleep 5
done

{
  date --iso-8601=seconds
  echo '$ kubectl config current-context'
  kubectl config current-context
  echo '$ kubectl get nodes -o wide'
  kubectl get nodes -o wide
  echo '$ kubectl get deployment,service,hpa,pods -n psi5120-ta1'
  kubectl get deployment,service,hpa,pods -n "${NAMESPACE}"
  echo '$ kubectl top nodes'
  kubectl top nodes
  echo '$ kubectl top pods -n psi5120-ta1'
  kubectl top pods -n "${NAMESPACE}"
} | tee "${EVIDENCE_DIR}/01_estado_inicial.txt"
