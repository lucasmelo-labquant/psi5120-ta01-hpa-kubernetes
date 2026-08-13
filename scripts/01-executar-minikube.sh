#!/usr/bin/env bash
set -euo pipefail

# Este script prepara o cluster e o estado inicial, mas não inicia a carga.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
PROFILE="psi5120-ta1"
NAMESPACE="psi5120-ta1"
EVIDENCE_DIR="${PROJECT_DIR}/evidencias/minikube"

"${SCRIPT_DIR}/00-preflight-local.sh"
mkdir -p "${EVIDENCE_DIR}"

date --iso-8601=seconds >"${EVIDENCE_DIR}/inicio_cluster.txt"
kubectl config current-context 2>/dev/null >"${EVIDENCE_DIR}/contexto_anterior.txt" || true

minikube start -p "${PROFILE}" --driver=docker --cpus=2 --memory=3072
kubectl config use-context "${PROFILE}"

if [[ "$(kubectl config current-context)" != "${PROFILE}" ]]; then
  echo "O contexto ativo não é o perfil local esperado: ${PROFILE}." >&2
  exit 1
fi

minikube addons enable metrics-server -p "${PROFILE}"
kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s

kubectl apply -f "${PROJECT_DIR}/manifests/00-namespace.yaml"
kubectl apply -f "${PROJECT_DIR}/manifests/01-aplicacao.yaml"
kubectl apply -f "${PROJECT_DIR}/manifests/02-hpa.yaml"
kubectl rollout status deployment/php-apache -n "${NAMESPACE}" --timeout=180s

# A API de métricas pode demorar alguns ciclos após o Deployment ficar pronto.
for attempt in {1..24}; do
  if kubectl top pods -n "${NAMESPACE}" >/dev/null 2>&1; then
    break
  fi
  if (( attempt == 24 )); then
    echo "Metrics Server não forneceu métricas dentro do tempo esperado." >&2
    exit 1
  fi
  sleep 5
done

# O HPA possui seu próprio ciclo de reconciliação e pode continuar mostrando
# <unknown> por alguns segundos mesmo depois de kubectl top funcionar.
for attempt in {1..24}; do
  hpa_cpu="$(kubectl get hpa php-apache -n "${NAMESPACE}" \
    -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' \
    2>/dev/null || true)"
  if [[ "${hpa_cpu}" =~ ^[0-9]+$ ]]; then
    break
  fi
  if (( attempt == 24 )); then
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

printf '\nEstado inicial pronto. A carga ainda não foi iniciada.\n'
