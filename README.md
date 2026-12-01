# Assistente de Apreensão Inteligente

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white)
![Django](https://img.shields.io/badge/Django-092E20?logo=django&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white)
![Ollama](https://img.shields.io/badge/Ollama-000000?logo=ollama&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini-8E75B2?logo=googlegemini&logoColor=white)

> 🏆 Projeto vencedor na categoria Aplicativo 2, entre oito grupos participantes, desenvolvido no âmbito da extensão universitária da Universidade de Brasília (UnB), em colaboração com a Polícia Civil do Distrito Federal (PCDF).

## Sobre o projeto

O **Assistente de Apreensão Inteligente** é uma solução de software desenvolvida no âmbito da extensão universitária da Universidade de Brasília (UnB), em colaboração com a Polícia Civil do Distrito Federal (PCDF).

A iniciativa aproxima a universidade das demandas reais da sociedade e do setor público, aplicando conhecimentos de Engenharia de Software e Inteligência Artificial à modernização dos processos de lavratura de autos de apreensão.

O sistema apoia equipes operacionais por meio do gerenciamento de operações, equipes, membros e alvos, do preenchimento estruturado de autos e itens apreendidos, do fluxo de revisão e aprovação com rastreabilidade de responsabilidades, da assistência por inteligência artificial e da geração de documentos em PDF.

A solução integra desenvolvimento mobile, arquitetura backend, automação documental e modelos de inteligência artificial locais e em nuvem, mantendo a supervisão humana nos processos de revisão e aprovação.


## English overview

The **Intelligent Seizure Assistant** is an award-winning software project developed as part of a university extension initiative at the University of Brasília (UnB), Brazil, in collaboration with the Civil Police of the Federal District (PCDF).

The initiative involved four application categories, with eight teams developing distinct solutions in each category.

Our project was selected as the winning solution among eight teams in the Application 2 category.

The application supports the modernization of official seizure documentation through structured digital workflows, operational management, AI-assisted form completion, human review and approval, and automated PDF generation.

Built with Django, Flutter, PostgreSQL, Docker, Gemini, and Ollama, the system integrates cloud-based and locally hosted AI models into a comprehensive software architecture.

The project aims to contribute to public-sector digital transformation while providing reusable technical knowledge and implementation references for developers interested in document automation, responsible AI integration, mobile development, and government technology.

## Funcionalidades

- Gestão de operações, equipes e membros.
- Cadastro e gerenciamento de alvos.
- Preenchimento estruturado de autos de apreensão.
- Cadastro e gerenciamento de itens apreendidos.
- Gestão de categorias e checklists.
- Fluxo de revisão e aprovação.
- Rastreabilidade de responsabilidades.
- Assistência ao preenchimento por inteligência artificial.
- Suporte a modelos de IA locais e em nuvem.
- Geração e download de documentos em PDF.
- Aplicativo mobile integrado a uma API REST.

## Impacto e propósito

O projeto busca contribuir para a transformação digital do setor público brasileiro por meio de tecnologias abertas, automação de processos e integração responsável de inteligência artificial.

Entre seus principais objetivos estão:

- Reduzir o esforço manual associado ao preenchimento de documentos.
- Melhorar a organização e a padronização das informações.
- Facilitar a revisão e a aprovação de documentos.
- Promover a rastreabilidade das responsabilidades.
- Apoiar a adoção responsável de inteligência artificial.
- Permitir a utilização de modelos de IA em infraestrutura local.
- Compartilhar conhecimento técnico com a comunidade acadêmica e de desenvolvimento de software.


## Tecnologias utilizadas

| Camada | Tecnologia |
| --- | --- |
| Backend | Python, Django e Django REST Framework |
| Mobile | Flutter e Dart |
| Banco de dados | PostgreSQL |
| Infraestrutura | Docker e Docker Compose |
| Inteligência artificial em nuvem | Google Gemini |
| Inteligência artificial local | Ollama |
| Documentação da API | Swagger e ReDoc |

## Estrutura principal

```text
.
├── backend/
│   └── Dockerfile
├── mobile/
├── imgs/
├── docker-compose.yml
├── .env.example
├── LICENSE
└── README.md
```

- `backend/` — aplicação Django, APIs, modelos e testes.
- `backend/Dockerfile` — imagem do backend Python/Django.
- `docker-compose.yml` — serviços de backend, PostgreSQL, lint, testes e IA local.
- `mobile/` — aplicativo desenvolvido em Flutter.
- `imgs/` — imagens e capturas de tela da aplicação.
- `.env.example` — template de variáveis de ambiente.
- `LICENSE` — licença do projeto.

## Começando

### Pré-requisitos

- Git.
- Docker.
- Docker Compose.
- Flutter SDK, caso deseje executar ou modificar o aplicativo mobile.
- Chave de API do Google AI Studio, caso utilize o Gemini.

### 1. Clonar o repositório

```bash
git clone https://github.com/Carlos-kadu/Assistente-de-Apreensao-Inteligente.git
cd Assistente-de-Apreensao-Inteligente
```

### 2. Preparar as variáveis de ambiente

Copie o arquivo de exemplo para `.env` e ajuste os valores conforme seu ambiente.

**Windows (PowerShell):**

```powershell
Copy-Item .env.example .env
```

**Linux ou macOS:**

```bash
cp .env.example .env
```

### 3. Subir o backend e o banco de dados

```bash
docker compose up --build
```

Isso irá criar os serviços principais:

| Serviço | Endereço |
| --- | --- |
| Backend | http://localhost:8000 |
| PostgreSQL | localhost:5432 |

### 4. Acessos úteis

| Recurso | Endereço |
| --- | --- |
| Swagger | http://localhost:8000/api/docs/ |
| ReDoc | http://localhost:8000/api/redoc/ |
| Health check | http://localhost:8000/api/health/ |

## Inteligência artificial

O sistema permite configurar diferentes provedores de inteligência artificial por meio da variável de ambiente `AI_PROVIDER`, definida no arquivo `.env`.

Essa abordagem permite alternar entre modelos hospedados em nuvem e modelos executados localmente, de acordo com os recursos computacionais e os requisitos do ambiente.

### Provedores suportados

| Provedor | Descrição |
| --- | --- |
| `gemini` | Google AI Studio / Gemini |
| `ollama_cpu` | Execução local de modelos via CPU |
| `ollama_gpu` | Execução local de modelos via GPU |

### Cenário 1: utilizar Gemini

Configure o arquivo `.env`:

```env
AI_PROVIDER=gemini
GOOGLE_API_KEY=seu_token_aqui
GOOGLE_AI_MODEL=gemini-3.1-flash-lite
GOOGLE_AI_MAX_ATTEMPTS=3
GOOGLE_AI_RETRY_DELAY_SECONDS=1.0
```

Suba os serviços:

```bash
docker compose up -d --build
```

Nesse modo, não é necessário iniciar os serviços do Ollama.

### Cenário 2: utilizar Ollama local (CPU)

Configure o arquivo `.env`:

```env
AI_PROVIDER=ollama_cpu
OLLAMA_HOST=http://ollama:11434
OLLAMA_MODEL=qwen3-vl:8b
OLLAMA_TIMEOUT_SECONDS=180
OLLAMA_KEEP_ALIVE=24h
```

Suba os serviços utilizando o perfil correspondente:

```bash
docker compose --profile ollama_cpu up -d --build
```

### Cenário 3: utilizar Ollama local (GPU)

Configure o arquivo `.env`:

```env
AI_PROVIDER=ollama_gpu
OLLAMA_HOST=http://ollama_gpu:11434
OLLAMA_MODEL=qwen3-vl:8b
OLLAMA_TIMEOUT_SECONDS=180
OLLAMA_KEEP_ALIVE=24h
```

Suba os serviços utilizando o perfil correspondente:

```bash
docker compose --profile ollama_gpu up -d --build
```

A execução por GPU depende da disponibilidade de hardware compatível e da configuração adequada do ambiente Docker.

## Qualidade e testes

O projeto disponibiliza comandos para análise estática, verificações de segurança, execução de testes e validação da qualidade do backend.

### Lint

```bash
docker compose --profile qa up backend-lint
```

### Verificações de segurança

```bash
docker compose --profile qa up backend-security
```

### Testes automatizados

```bash
docker compose --profile qa up backend-test
```

### Quality gate completo

```bash
docker compose --profile qa up backend-quality-gate
```

## Documentação do projeto

A documentação técnica complementar está disponível no repositório original da iniciativa de extensão universitária.

- [Documentação técnica do projeto](https://github.com/FCTE-UNB-EPS5/assistente-de-apreensao-inteligente-computer-vision-grupo-23-2/tree/docs)

## Imagens da aplicação

### Tela de login

![Tela de login](imgs/1.png)

### Gestão de usuários

![Gestão de usuários](imgs/2.png)

### Gestão de equipes

![Gestão de equipes](imgs/3.png)

### Gestão de suspeitos

![Gestão de suspeitos](imgs/4.png)

### Gestão de operações

![Gestão de operações](imgs/5.png)

### Gestão de categorias e checklists

![Gestão de categorias e checklists](imgs/6.png)

### Gestão de autos e itens apreendidos

![Gestão de autos e itens apreendidos](imgs/7.png)


## Autores

Projeto desenvolvido por estudantes de Engenharia de Software da Universidade de Brasília (UnB).

| Foto | Nome | GitHub |
| --- | --- | --- |
| <img src="https://avatars.githubusercontent.com/Carlos-kadu?size=100" width="80" alt="Carlos Eduardo Rodrigues" /> | Carlos Eduardo Rodrigues | [@Carlos-kadu](https://github.com/Carlos-kadu) |
| <img src="https://avatars.githubusercontent.com/patyhelenaa?size=100" width="80" alt="Patrícia Helena Macedo da Silva" /> | Patrícia Helena Macedo da Silva | [@patyhelenaa](https://github.com/patyhelenaa) |



## Licença

Este projeto é disponibilizado sob a licença **MIT**.

Consulte o arquivo [LICENSE](LICENSE) para obter mais informações.

---

Desenvolvido no âmbito da extensão universitária da Universidade de Brasília (UnB), em colaboração com a Polícia Civil do Distrito Federal (PCDF).
