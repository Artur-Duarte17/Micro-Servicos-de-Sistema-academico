# Sistema Acadêmico Distribuído

Este repositório centraliza a documentação do projeto final da disciplina de Sistemas Distribuídos.

## Objetivo

O projeto tem como objetivo demonstrar uma arquitetura distribuída baseada em microsserviços para um sistema acadêmico, utilizando Spring Boot, Eureka Server, RabbitMQ, gRPC e bancos H2 isolados por serviço.

## Microsserviços

- Eureka Server
- Aluno Service
- Disciplina Service
- Turma Service
- Matrícula Service
- Notificação Service
- Histórico Service
- API Gateway

## Organização

Cada microsserviço e componente de infraestrutura possui seu próprio repositório. O repositório centralizador registra os serviços como Git Submodules, fixando os commits utilizados pelo projeto. Esta pasta contém a documentação central, evidências, diagramas, arquivos de apoio, collection do Postman, relatório e slides.

Clone o repositório centralizador com `--recurse-submodules` para obter os serviços. Consulte o [README da raiz](../README.md) para as instruções completas.

## Subindo o ambiente com Docker Compose

O arquivo `docker-compose.yml` deste repositório sobe **todos** os serviços de uma vez (não é preciso rodar um a um). Só é necessário ter o **Docker** instalado — o build compila cada serviço em containers (Maven + Java 21), você não precisa instalar Java nem Maven localmente.

### 1. Clonar o projeto completo

Na pasta em que deseja manter o projeto:

```bash
git clone --recurse-submodules https://github.com/Artur-Duarte17/Micro-Servicos-de-Sistema-academico.git
cd Micro-Servicos-de-Sistema-academico
```

Se o repositório já foi clonado sem os serviços:

```bash
git submodule update --init --recursive
```

Os endereços individuais estão em [links-dos-repos.md](links-dos-repos.md).

### 2. Subir o ambiente integrado

A partir da raiz do repositório centralizador:

```bash
docker compose -f sd_academico_docs/docker-compose.yml up --build
docker compose -f sd_academico_docs/docker-compose.yml down
docker compose -f sd_academico_docs/docker-compose.yml logs -f matricula-service
```

A primeira execução demora alguns minutos, pois compila os serviços definidos no Docker Compose; depois as imagens podem ser reutilizadas em cache. O API Gateway está versionado como submódulo, mas ainda não está incluído na composição Docker atual; sua execução é independente.

### Portas (no host)

| Serviço             | Endereço                          |
|---------------------|-----------------------------------|
| Eureka (painel)     | http://localhost:8761             |
| matricula-service   | http://localhost:8081             |
| aluno-service       | http://localhost:8082             |
| disciplina-service  | http://localhost:8083             |
| turma-service       | http://localhost:8084 (HTTP) / 9093 (gRPC) |
| notificacao-service | http://localhost:8085             |
| historico-service   | http://localhost:8086             |
| RabbitMQ (painel)   | http://localhost:15672 (guest/guest) |

> Observação: o `turma-service` usa a porta **8084** (HTTP) para não conflitar com o `disciplina-service` (8083); o servidor gRPC do turma continua na **9093**.