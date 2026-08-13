#!/usr/bin/env bash
set -euo pipefail

# Prepara uma tela compacta para cada captura obrigatória do Minikube.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
NAMESPACE="psi5120-ta1"
PROFILE="psi5120-ta1"
MODE="${1:-}"

if [[ "$(kubectl config current-context 2>/dev/null || true)" != "${PROFILE}" ]]; then
  echo "Selecione ou inicie o contexto ${PROFILE} antes das capturas." >&2
  exit 1
fi

show_screen() {
  clear
  printf '$ date --iso-8601=seconds\n'
  date --iso-8601=seconds
  printf '\n$ kubectl config current-context\n'
  kubectl config current-context
  printf '\n$ kubectl get hpa,pods -n psi5120-ta1 -o wide\n'
  kubectl get hpa,pods -n "${NAMESPACE}" -o wide
  printf '\n$ kubectl top pods -n psi5120-ta1\n'
  kubectl top pods -n "${NAMESPACE}"
}

case "${MODE}" in
  inicial)
    kubectl delete pod load-generator -n "${NAMESPACE}" \
      --ignore-not-found --wait=true >/dev/null
    kubectl wait --for=condition=Available deployment/php-apache \
      -n "${NAMESPACE}" --timeout=120s >/dev/null
    current="$(kubectl get hpa php-apache -n "${NAMESPACE}" \
      -o jsonpath='{.status.currentReplicas}')"
    if [[ "${current}" != "1" ]]; then
      echo "O HPA ainda possui ${current} réplicas. Execute o modo apos primeiro." >&2
      exit 1
    fi
    show_screen
    ;;
  durante)
    kubectl delete pod load-generator -n "${NAMESPACE}" \
      --ignore-not-found --wait=true >/dev/null
    kubectl apply -f "${PROJECT_DIR}/manifests/03-load-generator.yaml" >/dev/null
    kubectl wait --for=condition=Ready pod/load-generator \
      -n "${NAMESPACE}" --timeout=120s >/dev/null
    printf 'Carga iniciada. Aguardando o HPA chegar a cinco réplicas...\n'
    for attempt in {1..36}; do
      current="$(kubectl get hpa php-apache -n "${NAMESPACE}" \
        -o jsonpath='{.status.currentReplicas}')"
      printf 'Tentativa %02d: %s réplica(s)\n' "${attempt}" "${current}"
      if [[ "${current}" == "5" ]]; then
        show_screen
        exit 0
      fi
      sleep 10
    done
    echo "O HPA não chegou a cinco réplicas dentro do tempo esperado." >&2
    exit 1
    ;;
  apos)
    kubectl delete pod load-generator -n "${NAMESPACE}" \
      --ignore-not-found --wait=true >/dev/null
    printf 'Carga encerrada. Aguardando o HPA retornar a uma réplica...\n'
    for attempt in {1..60}; do
      current="$(kubectl get hpa php-apache -n "${NAMESPACE}" \
        -o jsonpath='{.status.currentReplicas}')"
      printf 'Tentativa %02d: %s réplica(s)\n' "${attempt}" "${current}"
      if [[ "${current}" == "1" ]]; then
        show_screen
        exit 0
      fi
      sleep 10
    done
    echo "O HPA não retornou a uma réplica dentro do tempo esperado." >&2
    exit 1
    ;;
  *)
    echo "Uso: $0 {inicial|durante|apos}" >&2
    exit 2
    ;;
esac
