# Sistema Acadêmico Distribuído

Projeto acadêmico em equipe que demonstra uma arquitetura distribuída baseada em microsserviços para operações de um sistema acadêmico.

A solução combina comunicação síncrona por REST/OpenFeign e gRPC, mensageria assíncrona com RabbitMQ e descoberta de serviços com Eureka.

## Arquitetura

| Componente | Responsabilidade | Tecnologia |
|---|---|---|
| Aluno Service | Cadastro e consulta de alunos | Java / Spring Boot |
| Disciplina Service | Cadastro e consulta de disciplinas | Java / Spring Boot |
| Turma Service | Gestão de turmas e reserva de vagas; servidor gRPC | Java / Spring Boot / gRPC |
| Matrícula Service | Orquestração de matrículas e publicação de eventos | Java / Spring Boot / gRPC / RabbitMQ |
| Notificação Service | Consumo de eventos e registro de notificações | Java / Spring Boot / RabbitMQ |
| Histórico Service | Consumo de eventos e registro do histórico acadêmico | Java / Spring Boot / RabbitMQ |
| Eureka Server | Registro e descoberta de serviços | Spring Cloud Netflix Eureka |
| API Gateway | Ponto de entrada para as APIs | Spring Cloud Gateway |
| Mensageria | Filas e eventos de domínio | RabbitMQ |
| Documentação e execução | Relatório, evidências e ambiente integrado | Markdown / Docker Compose |

Cada serviço mantém seu próprio repositório e histórico. Este repositório funciona como projeto centralizador e registra as versões dos serviços por meio de Git Submodules.

## Estrutura

- `sd_academico_aluno_service/` — Aluno Service.
- `sd_academico_disciplina_service/` — Disciplina Service.
- `sd_academico_turma_service/` — Turma Service.
- `sd_academico_matricula_service/` — Matrícula Service.
- `sd_academico_notificacao_service/` — Notificação Service.
- `sd_academico_historico_service/` — Histórico Service.
- `sd_academico_eureka_server/` — Eureka Server.
- `sd_academico_gateway/` — API Gateway.
- `sd_academico_docs/` — documentação, evidências e Docker Compose.

## Clonar o projeto completo

É necessário clonar com os submódulos:

```bash
git clone --recurse-submodules https://github.com/Artur-Duarte17/Micro-Servicos-de-Sistema-academico.git
cd Micro-Servicos-de-Sistema-academico
```

Se o repositório já foi clonado sem os serviços, inicialize-os com:

```bash
git submodule update --init --recursive
```

## Executar o ambiente integrado

Com Docker e Docker Compose instalados, execute a partir da raiz do repositório:

```bash
docker compose -f sd_academico_docs/docker-compose.yml up --build
```

O arquivo Compose define o RabbitMQ, Eureka e os microsserviços que compõem o ambiente integrado. O API Gateway está versionado como submódulo, mas ainda não faz parte do Compose atual e precisa ser iniciado separadamente caso seja utilizado. Consulte [a documentação detalhada](sd_academico_docs/README.md) para entender os fluxos, contratos, portas e conceitos demonstrados.

## Comunicação entre serviços

- **REST/OpenFeign:** validações e consultas síncronas entre serviços.
- **gRPC:** reserva e liberação de vagas entre Matrícula e Turma.
- **RabbitMQ:** eventos de matrícula consumidos de forma independente por Notificação e Histórico.
- **Eureka:** registro e descoberta dos serviços pelo nome lógico.

## Participação

Projeto desenvolvido em equipe. Minha participação registrada inclui atividades nas frentes de RPC, Eureka, Aluno e Matrícula. A autoria dos demais componentes e da solução completa é compartilhada com os integrantes.

## Observações

- Os submódulos ficam fixados nos commits registrados neste repositório; atualizar um serviço exige atualizar o respectivo ponteiro do submódulo.
- O ZIP legado de Matrícula, se presente, não é necessário para clonar ou executar a composição atual.
- Este é um projeto acadêmico, não uma declaração de prontidão para produção.
