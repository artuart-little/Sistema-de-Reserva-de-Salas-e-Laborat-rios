# Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16 + FastAPI + React)

Projeto acadêmico de banco de dados com **100% da regra de negócio concentrada no PostgreSQL** (modelagem em 3FN, prevenção atômica de sobreposição com `btree_gist` + `tstzrange`, triggers de validação e auditoria, funções `SECURITY DEFINER`, views/materialized view e role restrita `app_reservas`) servido por uma API "casca" em **FastAPI + `psycopg` puro (sem ORM)** e interface enxuta em **React/Vite** (2 telas para as 4 funcionalidades exigidas).

---

## 1. Estrutura do Projeto

```text
sistema-reservas/
├── docker-compose.yml              # PostgreSQL 16 (porta 5432, fuso America/Sao_Paulo)
├── sql/
│   ├── 01_schema.sql               # btree_gist, ENUMs, DOMAIN, 6 tabelas (3FN) e sem_conflito
│   ├── 02_triggers.sql             # trg_validar_reserva e trg_auditoria_reserva (SESSION_USER)
│   ├── 03_functions.sql            # criar_reserva, cancelar_reserva, taxa_ocupacao (SECURITY DEFINER)
│   ├── 04_views.sql                # v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal + v_salas/v_usuarios
│   ├── 05_roles.sql                # role restrita app_reservas (zero acesso direto a tabelas)
│   ├── 06_seed.sql                 # 25 usuários, 15 salas, 10 recursos e ~12.500 reservas
│   └── 07_consultas_e_indices.sql  # 5 consultas analíticas + benchmark EXPLAIN (ANALYZE, BUFFERS)
├── backend/                        # FastAPI mínimo + psycopg puro (zero ORM / zero regra)
│   ├── requirements.txt
│   ├── conexao.py
│   ├── repositorio.py
│   └── main.py
├── frontend/                       # Interface React + Vite (Agenda do Dia + Ocupação Mensal)
└── docs/
    ├── modelagem.md                # DER conceitual/lógico em Mermaid, 3FN e ON DELETE
    ├── desempenho.md               # Planos reais EXPLAIN (ANALYZE, BUFFERS) antes × depois
    ├── concorrencia.md             # Roteiro e saída real em 2 sessões simultâneas psql
    └── guia_defesa_oral.md         # Perguntas/respostas e roteiro de demonstração (5 min)
```

---

## 2. Pré-requisitos e Execução Passo a Passo

- **Pré-requisitos:** Docker Desktop, Python 3.11+ (com `uv` ou `venv`/`pip`) e Node.js 18+ (`npm`).
- Não é necessário instalar `psql` nativamente no Windows: todos os comandos de banco rodam via `docker exec`.

### Passo 1 — Subir o PostgreSQL 16 (bootstrap automático `01` → `06`)

```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas
docker compose up -d --wait
```

> Para reconstruir o banco do zero a qualquer momento: `docker compose down -v && docker compose up -d --wait`.

### Passo 2 — Subir o Backend FastAPI (conectado exclusivamente como `app_reservas`)

```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas

# Na primeira vez, criar o ambiente virtual e instalar dependências:
uv venv .venv
uv pip install --python .\.venv\Scripts\python.exe -r .\backend\requirements.txt

# Iniciar a API na porta 8000 (Swagger disponível em http://localhost:8000/docs):
.\.venv\Scripts\python.exe -m uvicorn backend.main:app --reload --port 8000
```

### Passo 3 — Subir o Frontend React/Vite

Em outro terminal:

```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas\frontend

# Na primeira vez:
npm install

# Iniciar em http://localhost:5173:
npm run dev
```

---

## 3. Credenciais e IDs Úteis do Seed para Demonstração

### Credenciais do Banco (`sistema_reservas` em `localhost:5432`)

| Role | Senha | Privilégios | Uso |
| :--- | :--- | :--- | :--- |
| `app_reservas` | `app_reservas_123` | Apenas `SELECT` nas 5 views e `EXECUTE` nas 3 functions | Aplicação FastAPI e teste de concorrência |
| `postgres` | `postgres` | Superusuário administrativo | `REFRESH MATERIALIZED VIEW`, `07_consultas_e_indices.sql` e auditoria `log_reserva` |

### Registros de Referência no Seed (`06_seed.sql`)

| Entidade | ID / Código | Perfil / Tipo | Papel na demonstração |
| :--- | :--- | :--- | :--- |
| **Ana Carolina Mendes** | Usuário `#1` | `PROFESSOR` | Possui reserva amanhã das `08:00` às `10:00` em `LAB-B101`; ótima para criar e cancelar como titular |
| **Bruno Henrique Costa** | Usuário `#2` | `PROFESSOR` | Possui reservas futuras em `LAB-B101` (`10:00–12:00` amanhã e `08:00–10:00` no dia seguinte) |
| **Daniel Augusto Ferreira** | Usuário `#4` | `PROFESSOR` | Útil para demonstrar erro de permissão ao tentar cancelar reserva de terceiros |
| **Carla Beatriz Nogueira** | Usuário `#13` | `COORDENADOR` | Pode cancelar reservas de qualquer titular |
| **LAB-B101** | Sala `#6` | `LABORATORIO` (30 lug.) | Possui reservas futuras amanhã (ótima para testar `409 Conflict`, duração e capacidade) |
| **SALA-A101** | Sala `#1` | `SALA_AULA` (45 lug.) | Sala de aula padrão no Bloco A |

---

## 4. Comandos Prontos via `docker exec`

### Atualizar a Materialized View (sem bloquear leituras)
```powershell
docker exec postgres-reservas psql -U postgres -d sistema_reservas -c "REFRESH MATERIALIZED VIEW CONCURRENTLY mv_ocupacao_mensal;"
```

### Rodar as 5 Consultas Analíticas e o Benchmark `EXPLAIN (ANALYZE, BUFFERS)` (antes × depois dos 2 índices)
```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas
Get-Content -Raw -Encoding UTF8 .\sql\07_consultas_e_indices.sql | docker exec -i postgres-reservas psql -U postgres -d sistema_reservas
```

### Abrir 2 Sessões Simultâneas como `app_reservas` (Teste de Concorrência)
Execute o comando abaixo em **dois terminais PowerShell** e siga [docs/concorrencia.md](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/docs/concorrencia.md):
```powershell
docker exec -it -e PGPASSWORD=app_reservas_123 postgres-reservas psql -U app_reservas -d sistema_reservas
```

### Inspecionar Auditoria (`log_reserva`) e Provar Bloqueio da Role `app_reservas`
```powershell
# Ver eventos recentes registrados pelo trigger com SESSION_USER = app_reservas:
docker exec postgres-reservas psql -U postgres -d sistema_reservas -c "SELECT id, reserva_id, operacao, status_anterior, status_novo, executado_por, ocorrido_em FROM log_reserva ORDER BY id DESC LIMIT 10;"

# Provar bloqueio direto às tabelas como app_reservas (retorna ERROR: permission denied):
docker exec -e PGPASSWORD=app_reservas_123 postgres-reservas psql -U app_reservas -d sistema_reservas -c "SELECT * FROM reserva LIMIT 1;"
```

---
