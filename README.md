# Assistente de Apreensão Inteligente

Este projeto apoia equipes operacionais na lavratura de autos de apreensão por meio do cadastro de operações, equipes, membros e alvos, do preenchimento estruturado de autos e itens apreendidos, do fluxo de revisão e aprovação com trilha de responsabilidades, da análise assistida por IA para apoio ao preenchimento e da geração e download de PDF oficial.



## Visão geral

- Backend: Django + Django REST Framework
- Mobile: Flutter (código em `mobile/`)
- Banco de dados: PostgreSQL
- Infraestrutura local: Docker Compose
- AI: suporte a Ollama local e provedores de LLM via variáveis de ambiente

## Estrutura principal

- `backend/` - aplicação Django, APIs, modelos e testes
- `backend/Dockerfile` - imagem do backend Python/Django
- `docker-compose.yml` - serviços de backend, PostgreSQL, lint, testes e AI local
- `mobile/` - app Flutter para frontend móvel
- `.env.example` - template de variáveis de ambiente

## Começando

### 1) Preparar variáveis de ambiente

Copie o arquivo de exemplo para `.env` e ajuste os valores conforme seu ambiente:

```powershell
Copy-Item .env.example .env
```

### 2) Subir o backend e o banco

```powershell
docker compose up --build
```

Isso irá criar os serviços principais:

- `backend` em `http://localhost:8000`
- `db` em `localhost:5432`

### 3) Acessos úteis

- Swagger: `http://localhost:8000/api/docs/`
- ReDoc: `http://localhost:8000/api/redoc/`
- Health check: `http://localhost:8000/api/health/`

## Perfis opcionais

O tipo de IA usado pelo backend pode ser ajustado via variável de ambiente `AI_PROVIDER` no arquivo `.env`.

Valores suportados em `.env`:

- `gemini` — usa Google AI Studio / Gemini
- `ollama_cpu` — usa Ollama local em CPU
- `ollama_gpu` — usa Ollama local em GPU

Exemplo:

```powershell
AI_PROVIDER=ollama_cpu
```


## Qualidade e testes

- Lint: `docker compose --profile qa up backend-lint`
- Segurança: `docker compose --profile qa up backend-security`
- Testes: `docker compose --profile qa up backend-test`
- Quality gate completo: `docker compose --profile qa up backend-quality-gate`

## Documentação do projeto

A documentação técnica do projeto está disponível em:

- https://github.com/FCTE-UNB-EPS5/assistente-de-apreensao-inteligente-computer-vision-grupo-23-2/tree/docs

## Autores

| Foto | Nome | Matrícula | GitHub |
| --- | --- | --- | --- |
| <img class="pic-carlos" src="https://avatars.githubusercontent.com/Carlos-kadu?size=100" alt="Carlos Eduardo" /> | Carlos Eduardo Rodrigues | 221031265 | [Carlos-kadu](https://github.com/Carlos-kadu) |
| <img class="pic-patricia" src="https://avatars.githubusercontent.com/patyhelenaa?size=100" alt="Patrícia Helena" /> | Patrícia Helena Macedo da Silva | 221037993 | [patyhelenaa](https://github.com/patyhelenaa) |

