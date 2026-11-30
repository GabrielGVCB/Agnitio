# Agnitio

**Agnitio** (do latim *"reconhecimento"*) é uma plataforma de fotos de eventos (corridas, casamentos, formaturas, eventos corporativos). O fotógrafo cria um evento e sobe milhares de fotos; o sistema processa as imagens em segundo plano e publica uma galeria. O participante encontra as próprias fotos exclusivamente enviando uma selfie (reconhecimento facial ético com prova de vida e conformidade LGPD). Não existe busca por número de peito.

## Stack Tecnológica

- **API REST & Worker**: Java 25 (LTS), Spring Boot 4.x, Maven multi-módulo (Clean Architecture).
- **Visão Computacional**: Python 3.12+, FastAPI, InsightFace, pgvector.
- **Frontend**: Next.js, TypeScript, Tailwind CSS.
- **Bancos de Dados**: PostgreSQL 17 + Flyway (`photo-api`); PostgreSQL 17 + pgvector (`vision-service`).
- **Mensageria**: RabbitMQ 4.x (Exchange topic `photos`).
- **Cache & Rate Limiting**: Redis 8.x.
- **Armazenamento de Objetos**: Cloudflare R2 (produção) / MinIO (desenvolvimento local via S3 API).
- **Testes & Governança**: JUnit 5, AssertJ, Mockito, Testcontainers, ArchUnit.

## Estrutura do Monorepo

```
agnitio/
├── AGENTS.md                 # Regras e convenções para agentes de IA
├── README.md
├── docker-compose.yml        # Infraestrutura local completa
├── docs/                     # Arquitetura, ADRs e contratos assíncronos
├── backend/                  # Maven multi-módulo (Java 25 + Spring Boot 4.x)
│   ├── domain/               # Entidades de negócio puras (sem frameworks)
│   ├── application/          # Casos de uso e portas
│   ├── infrastructure/       # Adaptadores JPA, RabbitMQ, Redis, S3
│   ├── photo-api/            # Bootstrap da API REST
│   ├── image-worker/         # Bootstrap do Worker de processamento
│   └── architecture-tests/   # Validações arquiteturais estritas com ArchUnit
├── vision-service/           # Serviço Python de visão computacional
└── frontend/                 # Aplicação Next.js
```

## Comandos Rápidos

```bash
# Iniciar a infraestrutura local (Postgres, RabbitMQ, Redis, MinIO, Prometheus, Tempo, Loki, Grafana, Vision)
docker compose up -d

# Compilar e rodar todos os testes do backend (incluindo ArchUnit e Testcontainers)
cd backend && ./mvnw verify

# Versão rápida para o dia a dia: só testes unitários + ArchUnit (pula os ITs com Testcontainers)
cd backend && ./mvnw verify -DskipITs

# Rodar a API e o worker localmente (carrega o .env da raiz antes do spring-boot:run)
scripts/run-backend.sh photo-api
scripts/run-backend.sh image-worker

# Rodar testes do serviço de visão computacional
cd vision-service && pytest

# Rodar o frontend localmente
cd frontend && npm run dev
```

### Portais e Ferramentas Locais

- **Frontend**: [http://localhost:3000](http://localhost:3000)
- **API REST (photo-api)**: [http://localhost:8080](http://localhost:8080)
- **Serviço de Visão (vision-service)**: [http://localhost:8001](http://localhost:8001)
- **Grafana (Dashboards, Logs & Traces)**: [http://localhost:3001](http://localhost:3001) (admin/admin)
- **Prometheus (Métricas)**: [http://localhost:9090](http://localhost:9090)
- **MinIO Console (S3 Storage)**: [http://localhost:9001](http://localhost:9001) (minio_admin/minio_secret_key)
- **RabbitMQ Management**: [http://localhost:15673](http://localhost:15673) (agnitio_rabbit/rabbit_secret)

## Integração Contínua (CI)

O pipeline fica em [`.github/workflows/ci.yml`](.github/workflows/ci.yml) e roda no GitHub Actions a cada **push na `main`** e em todo **pull request para a `main`**. São três jobs independentes, executados em paralelo em `ubuntu-latest`:

| Job | O que faz | Quebra o build quando |
|---|---|---|
| **Backend Build, ArchUnit & Integration Tests** | Configura o JDK 25 (Eclipse Temurin) com cache do Maven e executa `./mvnw -B verify` no diretório `backend/` | Falha de compilação, teste unitário (domain/application), violação de regra de camadas no ArchUnit ou teste de integração com Testcontainers (Postgres, RabbitMQ, Redis, MinIO) |
| **Vision Service Tests (pytest)** | Configura o Python 3.12, instala o `vision-service` com o extra `dev` e executa `pytest` | Falha em teste do serviço de visão (API, pool do banco, motor de faces determinístico) |
| **Docker Compose Validation** | Executa `docker compose config --quiet` na raiz | O `docker-compose.yml` tem sintaxe ou configuração inválida |

Para reproduzir localmente o que o CI verifica:

```bash
cd backend && ./mvnw -B verify   # mesmo comando do job de backend (requer Docker para os Testcontainers)
docker compose config --quiet    # mesma validação do job de compose
```

> **Escopo atual:** o CI ainda não cobre o `frontend` (lint/build do Next.js). Esse build deve ser verificado manualmente antes de abrir um PR.

## Entrega Contínua (CD), Releases e Rollback

Detalhes e justificativas em [ADR 0006](docs/adr/0006-continuous-delivery-releases-and-rollback.md).

| Workflow | Quando roda | O que faz |
|---|---|---|
| [`cd.yml`](.github/workflows/cd.yml) | Depois de cada execução **verde** do CI em push na `main` | Calcula a próxima versão pelos Conventional Commits (`feat` → minor, `fix` → patch, `!`/`BREAKING CHANGE` → major), empacota os JARs, **aguarda aprovação** no environment `production`, faz o deploy e publica a Release `vX.Y.Z` com os artefatos |
| [`rollback.yml`](.github/workflows/rollback.yml) | Manual: *Actions → Rollback → Run workflow* | Recebe a tag de uma Release existente, **aguarda aprovação** em `production`, reimplanta os artefatos dela e a marca como **Latest**. Não altera a `main` |

Fluxo de uma mudança: Issue → branch `feature/<issue>-<descricao>` a partir da `main` → PR com título em Conventional Commits e `Closes #<issue>` → CI verde e revisão → merge → CD → aprovação em `production` → Release.

Para conferir localmente qual seria a próxima versão:

```bash
scripts/ci/next-version.sh
```

> O deploy é simulado ([`scripts/ci/deploy-production.sh`](scripts/ci/deploy-production.sh)): o projeto ainda não tem hospedagem, então o passo valida os artefatos e registra a versão implantada. A aprovação, a Release e o histórico de deployments são reais.

## Documentação Adicional

- [Arquitetura Geral](docs/architecture.md)
- [ADR 0001: Fundação e Clean Architecture](docs/adr/0001-foundation-and-architecture.md)
- [ADR 0002: Armazenamento S3 Local com MinIO e Alternativas](docs/adr/0002-s3-local-storage-minio.md)
- [ADR 0003: Arquitetura de Observabilidade Distribuída](docs/adr/0003-observability-stack.md)
- [ADR 0004: Reconhecimento Facial com pgvector e Conformidade LGPD](docs/adr/0004-facial-recognition-and-pgvector.md)
- [ADR 0005: Acesso do Participante sem Conta e Busca Pública de Eventos](docs/adr/0005-participant-access-and-public-event-search.md)
- [ADR 0006: Entrega Contínua, Releases Semânticas e Rollback](docs/adr/0006-continuous-delivery-releases-and-rollback.md)
- [Contratos de Mensagens Assíncronas](docs/contracts/README.md)

## Licença

Este projeto está sob a [PolyForm Noncommercial License 1.0.0](LICENSE).
O código pode ser estudado, modificado e usado para fins pessoais e
educacionais. Uso comercial não é permitido.
