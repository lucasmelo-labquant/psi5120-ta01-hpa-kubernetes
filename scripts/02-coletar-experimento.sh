#!/usr/bin/env bash
set -euo pipefail

# Executa carga, registra a expansão e acompanha a redução das réplicas.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
NAMESPACE="psi5120-ta1"
EXPECTED_CONTEXT="${EXPECTED_CONTEXT:-psi5120-ta1}"
TARGET="${TARGET:-minikube}"
EVIDENCE_DIR="${PROJECT_DIR}/evidencias/${TARGET}"
LOAD_TIMEOUT_SECONDS="${LOAD_TIMEOUT_SECONDS:-300}"
RECOVERY_TIMEOUT_SECONDS="${RECOVERY_TIMEOUT_SECONDS:-480}"
INTERVAL_SECONDS="${INTERVAL_SECONDS:-10}"

if [[ "$(kubectl config current-context)" != "${EXPECTED_CONTEXT}" ]]; then
  echo "Contexto incorreto. Esperado: ${EXPECTED_CONTEXT}." >&2
  exit 1
fi

mkdir -p "${EVIDENCE_DIR}"
monitor_file="${EVIDENCE_DIR}/monitoramento.tsv"
summary_file="${EVIDENCE_DIR}/resumo_tempos.txt"
printf 'fase\ttimestamp\treplicas_atuais\treplicas_desejadas\tcpu_atual\tcpu_alvo\n' \
  >"${monitor_file}"

sample() {
  local phase="$1"
  local timestamp current desired cpu_now cpu_target
  timestamp="$(date --iso-8601=seconds)"
  current="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.status.currentReplicas}')"
  desired="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.status.desiredReplicas}')"
  cpu_now="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null || true)"
  cpu_target="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.spec.metrics[0].resource.target.averageUtilization}')"
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
    "${phase}" "${timestamp}" "${current:-0}" "${desired:-0}" \
    "${cpu_now:-indisponivel}" "${cpu_target}" | tee -a "${monitor_file}"
}

sample inicial
load_start_epoch="$(date +%s)"
load_start_iso="$(date --iso-8601=seconds)"
kubectl delete pod load-generator -n "${NAMESPACE}" --ignore-not-found >/dev/null
kubectl apply -f "${PROJECT_DIR}/manifests/03-load-generator.yaml"
kubectl wait --for=condition=Ready pod/load-generator -n "${NAMESPACE}" --timeout=120s

first_scale_epoch=""
peak_replicas=1
deadline=$((load_start_epoch + LOAD_TIMEOUT_SECONDS))
while (( $(date +%s) < deadline )); do
  sample carga
  replicas="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.status.currentReplicas}')"
  if (( replicas > peak_replicas )); then
    peak_replicas="${replicas}"
  fi
  if [[ -z "${first_scale_epoch}" ]] && (( replicas > 1 )); then
    first_scale_epoch="$(date +%s)"
  fi
  if (( replicas >= 5 )); then
    break
  fi
  sleep "${INTERVAL_SECONDS}"
done

{
  date --iso-8601=seconds
  echo '$ kubectl get hpa,pods -n psi5120-ta1 -o wide'
  kubectl get hpa,pods -n "${NAMESPACE}" -o wide
  echo '$ kubectl top pods -n psi5120-ta1'
  kubectl top pods -n "${NAMESPACE}"
} | tee "${EVIDENCE_DIR}/02_durante_carga.txt"

kubectl delete pod load-generator -n "${NAMESPACE}" --wait=true
recovery_start_epoch="$(date +%s)"
recovery_start_iso="$(date --iso-8601=seconds)"
recovered_epoch=""
deadline=$((recovery_start_epoch + RECOVERY_TIMEOUT_SECONDS))
while (( $(date +%s) < deadline )); do
  sample recuperacao
  replicas="$(kubectl get hpa php-apache -n "${NAMESPACE}" -o jsonpath='{.status.currentReplicas}')"
  if (( replicas == 1 )); then
    recovered_epoch="$(date +%s)"
    break
  fi
  sleep "${INTERVAL_SECONDS}"
done

{
  date --iso-8601=seconds
  echo '$ kubectl get hpa,pods -n psi5120-ta1 -o wide'
  kubectl get hpa,pods -n "${NAMESPACE}" -o wide
  echo '$ kubectl top pods -n psi5120-ta1'
  kubectl top pods -n "${NAMESPACE}"
} | tee "${EVIDENCE_DIR}/03_apos_carga.txt"

{
  printf 'contexto=%s\n' "${EXPECTED_CONTEXT}"
  printf 'inicio_carga=%s\n' "${load_start_iso}"
  if [[ -n "${first_scale_epoch}" ]]; then
    printf 'tempo_primeira_escala_segundos=%s\n' "$((first_scale_epoch - load_start_epoch))"
  else
    printf 'tempo_primeira_escala_segundos=nao_observado\n'
  fi
  printf 'pico_replicas=%s\n' "${peak_replicas}"
  printf 'fim_carga=%s\n' "${recovery_start_iso}"
  if [[ -n "${recovered_epoch}" ]]; then
    printf 'tempo_reducao_segundos=%s\n' "$((recovered_epoch - recovery_start_epoch))"
  else
    printf 'tempo_reducao_segundos=nao_observado\n'
  fi
} | tee "${summary_file}"

{
  echo '$ kubectl describe hpa php-apache -n psi5120-ta1'
  kubectl describe hpa php-apache -n "${NAMESPACE}"
  echo '$ kubectl get events -n psi5120-ta1 --sort-by=.metadata.creationTimestamp'
  kubectl get events -n "${NAMESPACE}" --sort-by=.metadata.creationTimestamp
} >"${EVIDENCE_DIR}/04_hpa_eventos.txt"
