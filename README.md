# Sistema de Reserva de Salas e Laboratórios

Sistema web de agendamento de salas e laboratórios com toda a regra de negócio no **PostgreSQL 16**, API em **FastAPI + `psycopg`** (sem ORM) conectada pela role restrita `app_reservas`, e frontend em **React + Vite**.

---

## Como Executar

### Opção 1 — Tudo via Docker (PostgreSQL + Backend + Frontend)

Requer apenas **Docker Desktop**:

```powershell
docker compose up -d --build
```

- **Frontend:** `http://localhost:5173`
- **API / Swagger:** `http://localhost:8000/docs`
- **PostgreSQL:** `localhost:5432` (banco `sistema_reservas`)

Para parar ou recriar o banco do zero:
```powershell
docker compose down -v; docker compose up -d --build
```

---

### Opção 2 — Apenas o PostgreSQL no Docker (Backend e Frontend locais)

Requer **Docker Desktop**, **Python 3.11+** (`uv`) e **Node.js 18+**.

**1. Banco de dados (sobe e executa `sql/01` a `06` automaticamente):**
```powershell
docker compose -f docker-compose.db.yml up -d --wait
```

**2. Backend (porta `8000`):**
```powershell
# Na primeira vez:
uv venv .venv
uv pip install --python .\.venv\Scripts\python.exe -r .\backend\requirements.txt

# Executar:
.\.venv\Scripts\python.exe -m uvicorn backend.main:app --reload --port 8000
```

**3. Frontend (porta `5173`, em outro terminal):**
```powershell
cd frontend
npm install   # na primeira vez
npm run dev
```

---

## DER 

### Conceitual 

```mermaid
flowchart LR
    U["USUARIO<br/>(id, nome, email, matricula, perfil, criado_em)"]
    R["RESERVA<br/>(id, periodo, qtd_participantes, finalidade, status, motivo_cancelamento, criado_em, atualizado_em)"]
    S["SALA<br/>(id, codigo, nome, bloco, tipo, capacidade)"]
    REC["RECURSO<br/>(id, nome, descricao)"]
    L["LOG_RESERVA<br/>(id, operacao, status_anterior, status_novo, executado_por, ocorrido_em)"]

    REL_SOL{"solicita"}
    REL_REC{"recebe"}
    REL_POS{"possui (quantidade)"}
    REL_AUD{"audita"}

    U -- "(0,N)" --- REL_SOL
    REL_SOL -- "(1,1)" --- R

    S -- "(0,N)" --- REL_REC
    REL_REC -- "(1,1)" --- R

    S -- "(0,N)" --- REL_POS
    REL_POS -- "(0,N)" --- REC

    R -- "(0,N)" --- REL_AUD
    REL_AUD -- "(0,1)" --- L
```
---

### Lógico 

```mermaid
erDiagram
    USUARIO {
        serial id PK
        varchar nome
        email_valido email UK
        varchar matricula UK
        perfil_usuario perfil
        timestamptz criado_em
    }

    SALA {
        serial id PK
        varchar codigo UK
        varchar nome
        varchar bloco
        tipo_sala tipo
        int capacidade
    }

    RECURSO {
        serial id PK
        varchar nome UK
        varchar descricao
    }

    SALA_RECURSO {
        int sala_id PK,FK
        int recurso_id PK,FK
        int quantidade
    }

    RESERVA {
        serial id PK
        int sala_id FK
        int usuario_id FK
        tstzrange periodo
        int qtd_participantes
        varchar finalidade
        status_reserva status
        varchar motivo_cancelamento
        timestamptz criado_em
        timestamptz atualizado_em
    }

    LOG_RESERVA {
        serial id PK
        int reserva_id FK
        varchar operacao
        status_reserva status_anterior
        status_reserva status_novo
        varchar executado_por
        timestamptz ocorrido_em
    }

    USUARIO ||--o{ RESERVA : "solicita (RESTRICT)"
    SALA ||--o{ RESERVA : "recebe (RESTRICT)"
    SALA ||--o{ SALA_RECURSO : "possui (CASCADE)"
    RECURSO ||--o{ SALA_RECURSO : "compoe (RESTRICT)"
    RESERVA |o--o{ LOG_RESERVA : "audita (SET NULL)"
```
---
