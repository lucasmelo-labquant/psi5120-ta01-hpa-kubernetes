#!/usr/bin/env bash
set -euo pipefail

# Esta etapa é somente leitura e não cria recursos pagos.
export PATH="${HOME}/.local/bin:${PATH}"
REGION="${AWS_REGION:-us-east-1}"
for command_name in aws eksctl kubectl; do
  command -v "${command_name}" >/dev/null 2>&1 || {
    echo "Comando ausente: ${command_name}" >&2
    exit 1
  }
done

echo '$ aws sts get-caller-identity'
aws sts get-caller-identity
echo '$ aws configure get region'
aws configure get region || true
echo "$ aws eks list-clusters --region ${REGION}"
aws eks list-clusters --region "${REGION}"
echo "$ aws ec2 describe-instances --region ${REGION} (recursos TA01)"
aws ec2 describe-instances --region "${REGION}" \
  --filters 'Name=tag:Project,Values=PSI5120-TA01' \
  'Name=instance-state-name,Values=pending,running,stopping,stopped' \
  --query 'Reservations[].Instances[].[InstanceId,State.Name,InstanceType]' \
  --output table
