# Autoescalamento com Kubernetes e Amazon EKS

Implementação reproduzível de um servidor web com Horizontal Pod Autoscaler
(HPA) em dois ambientes: Minikube local e Amazon EKS.

O experimento usa os mesmos objetos Kubernetes nos dois clusters. Um gerador
interno produz carga HTTP, enquanto o HPA mantém entre uma e cinco réplicas com
meta de 50% de utilização média de CPU.

## Estrutura

- `manifests/`: namespace, aplicação, Service, HPA e gerador de carga;
- `scripts/`: preparação, execução, coleta, captura e limpeza;
- `eks/cluster.yaml`: configuração econômica do cluster EKS;
- `roteiro/`: roteiro detalhado de implantação e testes em LaTeX.

Todos os manifestos e scripts possuem comentários sobre sua finalidade e seus
principais parâmetros.

## Pré-requisitos

Para o experimento local:

- Ubuntu ou WSL2;
- Docker;
- `kubectl`;
- Minikube.

Para o experimento em nuvem:

- AWS CLI;
- `eksctl`;
- identidade AWS com permissões adequadas;
- região `us-east-1` ou adaptação explícita da configuração.

## Execução local

```bash
scripts/00-preflight-local.sh
scripts/01-executar-minikube.sh
TARGET=minikube EXPECTED_CONTEXT=psi5120-ta1 scripts/02-coletar-experimento.sh
scripts/03-limpar-minikube.sh
```

## Execução no EKS

A criação do EKS gera cobrança. Revise `eks/cluster.yaml`, confirme os preços e
as permissões da conta e remova o cluster imediatamente após o experimento.

```bash
scripts/11-validar-aws.sh
ALLOW_AWS_CHARGES=YES scripts/12-criar-eks.sh
scripts/13-executar-eks.sh
scripts/14-coletar-eks.sh
scripts/15-limpar-eks.sh
```

O script de limpeza usa espera pela conclusão e executa uma auditoria final de
recursos potencialmente cobrados.

## Resultados observados

Na execução documentada, os dois ambientes escalaram de uma para cinco
réplicas e retornaram a uma réplica após a carga. A primeira escala ocorreu em
92 segundos no Minikube e 62 segundos no EKS. A redução completa levou 417 e
369 segundos, respectivamente.

Esses valores descrevem uma execução curta e não constituem comparação
estatística de desempenho entre as plataformas.
