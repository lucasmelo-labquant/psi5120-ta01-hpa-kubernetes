#!/usr/bin/env bash
set -euo pipefail

# Consultas somente leitura para localizar artefatos que ainda possam cobrar.
export PATH="${HOME}/.local/bin:${PATH}"
REGION="${AWS_REGION:-us-east-1}"
echo 'Clusters EKS:'
aws eks list-clusters --region "${REGION}" --output table
echo 'Instâncias EC2 com tag do projeto:'
aws ec2 describe-instances --region "${REGION}" \
  --filters 'Name=tag:Project,Values=PSI5120-TA01' \
  'Name=instance-state-name,Values=pending,running,stopping,stopped' \
  --query 'Reservations[].Instances[].[InstanceId,State.Name]' --output table
echo 'Volumes EBS disponíveis com tag do projeto:'
aws ec2 describe-volumes --region "${REGION}" \
  --filters 'Name=tag:Project,Values=PSI5120-TA01' 'Name=status,Values=available' \
  --query 'Volumes[].[VolumeId,Size,State]' --output table
echo 'NAT Gateways não removidos:'
aws ec2 describe-nat-gateways --region "${REGION}" \
  --filter 'Name=tag:Project,Values=PSI5120-TA01' \
  'Name=state,Values=pending,available,deleting' \
  --query 'NatGateways[].[NatGatewayId,State]' --output table
echo 'Elastic IPs com tag do projeto:'
aws ec2 describe-addresses --region "${REGION}" \
  --filters 'Name=tag:Project,Values=PSI5120-TA01' \
  --query 'Addresses[].[AllocationId,AssociationId,PublicIp]' --output table
echo 'Load Balancers relacionados ao nome do projeto:'
aws elbv2 describe-load-balancers --region "${REGION}" \
  --query "LoadBalancers[?contains(LoadBalancerName, 'psi5120')].[LoadBalancerName,State.Code]" \
  --output table
echo 'Stacks CloudFormation do cluster ainda ativas:'
aws cloudformation describe-stacks --region "${REGION}" \
  --query "Stacks[?contains(StackName, 'psi5120-ta1-eks')].[StackName,StackStatus]" \
  --output table 2>/dev/null || true
echo 'VPCs criadas para o cluster:'
aws ec2 describe-vpcs --region "${REGION}" \
  --filters 'Name=tag:alpha.eksctl.io/cluster-name,Values=psi5120-ta1-eks' \
  --query 'Vpcs[].[VpcId,State,CidrBlock]' --output table
