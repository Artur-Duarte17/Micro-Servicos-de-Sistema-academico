[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $HOME "source\Micro-Servicos-de-Sistema-academico-monorepo")
)

$ErrorActionPreference = "Stop"

$CentralRepository = "https://github.com/Artur-Duarte17/Micro-Servicos-de-Sistema-academico.git"
$CentralBranch = "artur"
$MigrationBranch = "chore/monorepo-microsservicos"

$Services = @(
    @{ Name = "Aluno Service";        Url = "https://github.com/Artur-Duarte17/sd_academico_aluno_service.git";        Ref = "main"; Prefix = "services/aluno-service" },
    @{ Name = "Disciplina Service";   Url = "https://github.com/Artur-Duarte17/sd_academico_disciplina_service.git";   Ref = "main"; Prefix = "services/disciplina-service" },
    @{ Name = "Turma Service";        Url = "https://github.com/Artur-Duarte17/sd_academico_turma_service.git";        Ref = "main"; Prefix = "services/turma-service" },
    @{ Name = "Matrícula Service";    Url = "https://github.com/Artur-Duarte17/sd_academico_matricula_service.git";    Ref = "main"; Prefix = "services/matricula-service" },
    @{ Name = "Notificação Service";  Url = "https://github.com/Artur-Duarte17/sd_academico_notificacao_service.git";  Ref = "main"; Prefix = "services/notificacao-service" },
    @{ Name = "Histórico Service";    Url = "https://github.com/Artur-Duarte17/sd_academico_historico_service.git";    Ref = "main"; Prefix = "services/historico-service" },
    @{ Name = "Eureka Server";        Url = "https://github.com/Artur-Duarte17/sd_academico_eureka_server.git";        Ref = "main"; Prefix = "services/eureka-server" },
    @{ Name = "API Gateway";          Url = "https://github.com/Artur-Duarte17/sd_academico_gateway.git";              Ref = "main"; Prefix = "services/api-gateway" }
)

$LegacySubmodules = @(
    "sd_academico_aluno_service",
    "sd_academico_disciplina_service",
    "sd_academico_turma_service",
    "sd_academico_matricula_service",
    "sd_academico_notificacao_service",
    "sd_academico_historico_service",
    "sd_academico_eureka_server",
    "sd_academico_gateway"
)

function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)][string]$RepositoryPath,
        [Parameter(Mandatory = $true)][string[]]$GitArguments
    )

    & git -C $RepositoryPath @GitArguments
    if ($LASTEXITCODE -ne 0) {
        throw "Falha ao executar: git $($GitArguments -join ' ')"
    }
}

Write-Host ""
Write-Host "=== Migração do Sistema Acadêmico para Monorepo ===" -ForegroundColor Cyan
Write-Host "Os repositórios serão clonados diretamente do GitHub."
Write-Host "Nenhum repositório remoto será excluído ou alterado."
Write-Host ""

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git não foi encontrado. Instale o Git for Windows e execute novamente."
}

$subtreeHelp = (& git subtree -h 2>&1 | Out-String)
if ($subtreeHelp -notmatch "usage: git subtree") {
    throw "O comando git subtree não está disponível nesta instalação. Instale ou atualize o Git for Windows e tente novamente."
}

$identity = & git var GIT_COMMITTER_IDENT 2>$null
if ($LASTEXITCODE -ne 0 -or -not $identity) {
    throw "O Git não tem identidade configurada. Configure user.name e user.email antes de executar a migração."
}

$Destination = [System.IO.Path]::GetFullPath($Destination)
$ParentDirectory = Split-Path -Parent $Destination

if (Test-Path $Destination) {
    throw "A pasta de destino já existe: $Destination. Escolha outra pasta ou remova somente essa pasta de tentativa anterior."
}

if (-not (Test-Path $ParentDirectory)) {
    New-Item -ItemType Directory -Path $ParentDirectory -Force | Out-Null
}

Write-Host "[1/5] Clonando o repositório centralizador..." -ForegroundColor Yellow
& git clone --branch $CentralBranch --single-branch --no-recurse-submodules $CentralRepository $Destination
if ($LASTEXITCODE -ne 0) {
    throw "Não foi possível clonar o repositório centralizador."
}

Invoke-Git $Destination @("switch", "-c", $MigrationBranch)

$ImportedTips = @()

Write-Host ""
Write-Host "[2/5] Incorporando os oito serviços com histórico Git completo..." -ForegroundColor Yellow
foreach ($service in $Services) {
    Write-Host "  -> $($service.Name): $($service.Prefix)"

    $remoteLine = & git ls-remote $service.Url "refs/heads/$($service.Ref)"
    if ($LASTEXITCODE -ne 0 -or -not $remoteLine) {
        throw "Não foi possível localizar a branch $($service.Ref) de $($service.Name)."
    }

    $sourceSha = (($remoteLine | Select-Object -First 1) -split "\s+")[0]
    if ($sourceSha -notmatch "^[0-9a-f]{40}$") {
        throw "SHA de origem inválido para $($service.Name)."
    }

    Invoke-Git $Destination @(
        "subtree",
        "add",
        "--prefix=$($service.Prefix)",
        $service.Url,
        $service.Ref
    )

    & git -C $Destination cat-file -e "$sourceSha^{commit}"
    if ($LASTEXITCODE -ne 0) {
        throw "O histórico original de $($service.Name) não foi encontrado após a incorporação."
    }

    $ImportedTips += [pscustomobject]@{
        Name = $service.Name
        Prefix = $service.Prefix
        Commit = $sourceSha
    }
}

Write-Host ""
Write-Host "[3/5] Convertendo a documentação e o Docker Compose para a estrutura do monorepo..." -ForegroundColor Yellow

foreach ($legacyPath in $LegacySubmodules) {
    Invoke-Git $Destination @("rm", "--cached", "-f", $legacyPath)
}
Invoke-Git $Destination @("rm", "-f", ".gitmodules")

Invoke-Git $Destination @("mv", "sd_academico_docs", "docs")
Invoke-Git $Destination @("mv", "docs/docker-compose.yml", "docker-compose.yml")

$composePath = Join-Path $Destination "docker-compose.yml"
$compose = Get-Content -LiteralPath $composePath -Raw -Encoding UTF8
$servicesIndex = $compose.IndexOf("services:")
if ($servicesIndex -lt 0) {
    throw "Não foi possível localizar a seção services: no Docker Compose."
}

$composeHeader = @'
name: sd-academico

# Execute na raiz do monorepo: docker compose up --build
# Os contextos de build ficam em ./services/.

services:
'@
$compose = $composeHeader + $compose.Substring($servicesIndex + "services:".Length)

$PathMap = @{
    "../sd_academico_aluno_service"       = "./services/aluno-service"
    "../sd_academico_disciplina_service"  = "./services/disciplina-service"
    "../sd_academico_turma_service"       = "./services/turma-service"
    "../sd_academico_matricula_service"   = "./services/matricula-service"
    "../sd_academico_notificacao_service" = "./services/notificacao-service"
    "../sd_academico_historico_service"   = "./services/historico-service"
    "../sd_academico_eureka_server"       = "./services/eureka-server"
}
foreach ($oldPath in $PathMap.Keys) {
    $compose = $compose.Replace($oldPath, $PathMap[$oldPath])
}
Set-Content -LiteralPath $composePath -Value $compose -Encoding UTF8

$rootReadme = @'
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
| API Gateway | Ponto de entrada e roteamento das APIs | Spring Cloud Gateway |
| Mensageria | Filas e eventos de domínio | RabbitMQ |

## Estrutura do repositório

    .
    ├── services/
    │   ├── aluno-service/
    │   ├── disciplina-service/
    │   ├── turma-service/
    │   ├── matricula-service/
    │   ├── notificacao-service/
    │   ├── historico-service/
    │   ├── eureka-server/
    │   └── api-gateway/
    ├── docs/
    │   ├── diagramas/
    │   ├── evidencias/
    │   ├── postman/
    │   ├── relatorio/
    │   └── slides/
    ├── docker-compose.yml
    └── README.md

Cada serviço possui seu próprio código e configuração dentro de services/. Os históricos Git originais foram incorporados sem squash, preservando os commits e seus autores. A documentação, evidências e materiais acadêmicos ficam em docs/.

## Executar o ambiente integrado

Com Docker e Docker Compose instalados, execute na raiz do repositório:

    docker compose up --build

Para encerrar:

    docker compose down

Para acompanhar os logs da matrícula:

    docker compose logs -f matricula-service

O Compose integra RabbitMQ, Eureka e os seis microsserviços configurados. O API Gateway está presente no monorepo, mas não integra a composição Docker atual; sua execução permanece independente.

## Portas

| Serviço | Endereço |
|---|---|
| Eureka (painel) | http://localhost:8761 |
| Matrícula Service | http://localhost:8081 |
| Aluno Service | http://localhost:8082 |
| Disciplina Service | http://localhost:8083 |
| Turma Service | http://localhost:8084 (HTTP) / 9093 (gRPC) |
| Notificação Service | http://localhost:8085 |
| Histórico Service | http://localhost:8086 |
| RabbitMQ (painel) | http://localhost:15672 |

O RabbitMQ utiliza as credenciais de desenvolvimento guest/guest, conforme a configuração atual do Compose. Não reutilize essas credenciais em produção.

## Comunicação entre serviços

- **REST/OpenFeign:** validações e consultas síncronas entre serviços.
- **gRPC:** reserva e liberação de vagas entre Matrícula e Turma.
- **RabbitMQ:** eventos de matrícula consumidos de forma independente por Notificação e Histórico.
- **Eureka:** registro e descoberta dos serviços pelo nome lógico.

## Participação

Projeto desenvolvido em equipe. Minha participação registrada inclui atividades nas frentes de RPC, Eureka, Aluno e Matrícula. A autoria dos demais componentes e da solução completa é compartilhada com os integrantes.

## Histórico e repositórios de origem

Os repositórios individuais que deram origem aos diretórios de services/ foram preservados no GitHub como referência histórica da migração. A partir desta consolidação, o monorepo passa a ser a referência principal do projeto.

Consulte docs/links-dos-repos.md para ver os repositórios de origem.

## Escopo

Este é um projeto acadêmico. A composição demonstra integração entre serviços, mas não representa, por si só, uma declaração de prontidão para produção.
'@

$docsReadme = @'
# Documentação — Sistema Acadêmico Distribuído

Esta pasta reúne a documentação central do projeto final da disciplina de Sistemas Distribuídos, além de evidências, diagramas, materiais de apoio, collection do Postman, relatório e slides.

## Organização

- diagramas/ — diagramas da arquitetura.
- evidencias/ — evidências da execução e validação.
- postman/ — collections e materiais de teste.
- relatorio/ — relatório acadêmico.
- slides/ — apresentação do projeto.
- links-dos-repos.md — endereços dos repositórios que originaram os serviços.

O código dos oito componentes está centralizado em ../services/. Cada serviço permanece em uma pasta real do mesmo repositório, sem dependência de Git Submodules.

## Executar o ambiente integrado

Com Docker e Docker Compose instalados, execute os comandos a partir da raiz do monorepo:

    docker compose up --build
    docker compose down
    docker compose logs -f matricula-service

A primeira execução demora alguns minutos, pois o Docker compila os serviços. As imagens geradas podem ser reutilizadas em execuções posteriores.

O API Gateway está incluído no monorepo, mas ainda não faz parte do Docker Compose atual. Sua execução é independente.

## Portas

| Serviço | Endereço |
|---|---|
| Eureka (painel) | http://localhost:8761 |
| Matrícula Service | http://localhost:8081 |
| Aluno Service | http://localhost:8082 |
| Disciplina Service | http://localhost:8083 |
| Turma Service | http://localhost:8084 (HTTP) / 9093 (gRPC) |
| Notificação Service | http://localhost:8085 |
| Histórico Service | http://localhost:8086 |
| RabbitMQ (painel) | http://localhost:15672 (guest/guest) |

Para visão geral da arquitetura, participação e comunicação entre serviços, consulte o README principal.
'@

$originLinks = @'
# Repositórios de origem — Sistema Acadêmico Distribuído

O projeto foi consolidado em um único monorepo. Os links abaixo apontam para os repositórios individuais que deram origem a cada diretório e foram preservados como referência histórica.

A referência principal do código, após a migração, é o repositório centralizador:

https://github.com/Artur-Duarte17/Micro-Servicos-de-Sistema-academico

## Serviços

| Diretório no monorepo | Repositório de origem |
|---|---|
| services/aluno-service | https://github.com/Artur-Duarte17/sd_academico_aluno_service |
| services/disciplina-service | https://github.com/Artur-Duarte17/sd_academico_disciplina_service |
| services/turma-service | https://github.com/Artur-Duarte17/sd_academico_turma_service |
| services/matricula-service | https://github.com/Artur-Duarte17/sd_academico_matricula_service |
| services/notificacao-service | https://github.com/Artur-Duarte17/sd_academico_notificacao_service |
| services/historico-service | https://github.com/Artur-Duarte17/sd_academico_historico_service |
| services/eureka-server | https://github.com/Artur-Duarte17/sd_academico_eureka_server |
| services/api-gateway | https://github.com/Artur-Duarte17/sd_academico_gateway |

Os repositórios de origem não são excluídos nem modificados por este procedimento. Depois da migração e da validação, novas alterações do projeto devem ser feitas no monorepo para evitar divergência entre cópias.
'@

Set-Content -LiteralPath (Join-Path $Destination "README.md") -Value $rootReadme -Encoding UTF8
Set-Content -LiteralPath (Join-Path $Destination "docs\README.md") -Value $docsReadme -Encoding UTF8
Set-Content -LiteralPath (Join-Path $Destination "docs\links-dos-repos.md") -Value $originLinks -Encoding UTF8

$gitignore = @'
# Java / Maven
**/target/
**/build/

# IDEs
.idea/
.vscode/
*.iml

# Local configuration and secrets
.env
.env.*
!.env.example

# Logs and operating-system files
*.log
.DS_Store
Thumbs.db
'@
Set-Content -LiteralPath (Join-Path $Destination ".gitignore") -Value $gitignore -Encoding UTF8

Write-Host ""
Write-Host "[4/5] Validando os históricos e a ausência de submódulos..." -ForegroundColor Yellow

$indexEntries = & git -C $Destination ls-files --stage
if ($LASTEXITCODE -ne 0) {
    throw "Não foi possível inspecionar o índice Git."
}
if ($indexEntries | Select-String "^160000 ") {
    throw "Ainda existem entradas de submódulo no índice. A migração foi interrompida antes do commit."
}

foreach ($tip in $ImportedTips) {
    & git -C $Destination cat-file -e "$($tip.Commit)^{commit}"
    if ($LASTEXITCODE -ne 0) {
        throw "O commit original de $($tip.Name) não está presente no monorepo."
    }
    Write-Host "  OK: $($tip.Name) — $($tip.Commit.Substring(0, 10))"
}

Invoke-Git $Destination @("add", "-A")
Invoke-Git $Destination @("commit", "-m", "refactor: consolidate academic services into monorepo")

Write-Host ""
Write-Host "[5/5] Migração local concluída." -ForegroundColor Green
Write-Host "Pasta: $Destination"
Write-Host "Branch: $MigrationBranch"
Write-Host "Os oito históricos originais foram incorporados sem squash."
Write-Host "Os repositórios de origem continuam intactos no GitHub."
Write-Host ""

$pushAnswer = Read-Host "Deseja enviar esta branch para o GitHub agora? Digite S para confirmar"
if ($pushAnswer -match "^(s|sim)$") {
    Invoke-Git $Destination @("push", "-u", "origin", $MigrationBranch)
    Write-Host ""
    Write-Host "Branch enviada. A próxima etapa será revisar e abrir o Pull Request." -ForegroundColor Green
} else {
    Write-Host "A branch ficou somente no computador. Quando quiser enviá-la, execute:"
    Write-Host ('git -C "{0}" push -u origin {1}' -f $Destination, $MigrationBranch)
}

Write-Host ""
Write-Host "Nenhum repositório antigo foi excluído, arquivado ou alterado."
