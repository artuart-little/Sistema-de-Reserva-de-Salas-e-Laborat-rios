# Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16 + FastAPI + React)

Projeto acadêmico de Banco de Dados com **100% da regra de negócio concentrada no PostgreSQL** (modelagem em 3FN, prevenção atômica de sobreposição com `btree_gist` + `tstzrange`, 2 triggers, 3 functions `SECURITY DEFINER`, views/materialized view e role restrita `app_reservas`), servido por uma API "casca" em **FastAPI + `psycopg` puro (sem ORM)** e interface enxuta em **React/Vite** (2 telas para as 4 funcionalidades exigidas).

---

## 1. Estrutura do Projeto

```text
sistema-reservas/
├── docker-compose.yml              # PostgreSQL 16 (porta 5432, fuso America/Sao_Paulo)
├── sql/
│   ├── 01_schema.sql               # btree_gist, ENUMs, DOMAIN, 6 tabelas (SERIAL, 3FN) e sem_conflito
│   ├── 02_triggers.sql             # trg_validar_reserva e trg_auditoria_reserva (SESSION_USER)
│   ├── 03_functions.sql            # criar_reserva, cancelar_reserva, taxa_ocupacao (SECURITY DEFINER)
│   ├── 04_views.sql                # v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal + v_salas/v_usuarios
│   ├── 05_roles.sql                # role restrita app_reservas (zero acesso direto às tabelas)
│   ├── 06_seed.sql                 # 25 usuários, 15 salas, 10 recursos e 12.503 reservas
│   └── 07_consultas_e_indices.sql  # 5 consultas analíticas + benchmark EXPLAIN ANALYZE
├── backend/                        # FastAPI mínimo + psycopg puro (zero ORM / zero regra)
│   ├── requirements.txt
│   ├── conexao.py
│   ├── repositorio.py
│   └── main.py
├── frontend/                       # Interface React + Vite (Agenda do Dia + Ocupação Mensal)
└── docs/
    ├── modelagem.md                # DER conceitual (Peter Chen) / lógico, DFs e prova de 3FN
    ├── desempenho.md               # 5 consultas analíticas e planos reais EXPLAIN ANALYZE antes × depois
    └── concorrencia.md             # Roteiro e resultado real em 2 sessões simultâneas psql
```

> **Guia completo para a apresentação e defesa oral:** [Resumo.md](file:///C:/Users/Artur/cdia/2026.2/BD/Resumo.md).

---

## 2. Pré-requisitos e Execução Passo a Passo

- **Pré-requisitos:** Docker Desktop, Python 3.11+ (com `uv` ou `venv`/`pip`) e Node.js 18+ (`npm`).
- Não é necessário instalar `psql` nativamente no Windows: todos os comandos rodam via `docker exec`.

### Passo 1 — Subir o PostgreSQL 16 (execução automática `01` → `06`)

```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas
docker compose up -d --wait
```

> Para recriar o banco do zero a qualquer momento: `docker compose down -v; docker compose up -d --wait`.

### Passo 2 — Subir o Backend FastAPI (conectado exclusivamente como `app_reservas`)

```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas

# Na primeira vez, criar o ambiente virtual e instalar dependências:
uv venv .venv
uv pip install --python .\.venv\Scripts\python.exe -r .\backend\requirements.txt

# Iniciar a API na porta 8000 (Swagger em http://localhost:8000/docs):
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

### Registros de Referência no Seed ([06_seed.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/06_seed.sql))

| Entidade | ID / Código | Perfil / Tipo | Papel na demonstração |
| :--- | :--- | :--- | :--- |
| **Ana Carolina Mendes** | Usuário `#1` | `PROFESSOR` | Reserva amanhã `08:00–10:00` em `LAB-B101`; ótima para criar e cancelar como titular |
| **Bruno Henrique Costa** | Usuário `#2` | `PROFESSOR` | Reservas futuras em `LAB-B101` (`10:00–12:00` amanhã e `08:00–10:00` no dia seguinte) |
| **Daniel Augusto Ferreira** | Usuário `#4` | `PROFESSOR` | Útil para testar erro de permissão ao tentar cancelar reserva de outro usuário |
| **Carla Beatriz Nogueira** | Usuário `#13` | `COORDENADOR` | Pode cancelar reservas de qualquer titular |
| **LAB-B101** | Sala `#6` | `LABORATORIO` (30 lug.) | Possui reservas amanhã (ótima para testar `409 Conflict`, duração e capacidade) |
| **SALA-A101** | Sala `#1` | `SALA_AULA` (45 lug.) | Sala de aula padrão no Bloco A |

---

## 4. Comandos Prontos via `docker exec`

### Atualizar a Materialized View
```powershell
docker exec postgres-reservas psql -U postgres -d sistema_reservas -c "REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;"
```

### Rodar as 5 Consultas Analíticas e o Benchmark `EXPLAIN ANALYZE` (antes × depois dos 2 índices)
```powershell
cd C:\Users\Artur\cdia\2026.2\BD\sistema-reservas
Get-Content -Raw -Encoding UTF8 .\sql\07_consultas_e_indices.sql | docker exec -i postgres-reservas psql -U postgres -d sistema_reservas
```

### Abrir 2 Sessões Simultâneas como `app_reservas` (Teste de Concorrência)
Execute em **dois terminais PowerShell** e siga [docs/concorrencia.md](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/docs/concorrencia.md):
```powershell
docker exec -it -e PGPASSWORD=app_reservas_123 postgres-reservas psql -U app_reservas -d sistema_reservas
```

### Inspecionar Auditoria (`log_reserva`) e Provar Bloqueio da Role `app_reservas`
```powershell
# Ver eventos recentes gravados pelo trigger com SESSION_USER = app_reservas:
docker exec postgres-reservas psql -U postgres -d sistema_reservas -c "SELECT * FROM log_reserva ORDER BY id DESC LIMIT 10;"

# Provar bloqueio direto às tabelas como app_reservas (retorna ERROR: permission denied):
docker exec -e PGPASSWORD=app_reservas_123 postgres-reservas psql -U app_reservas -d sistema_reservas -c "SELECT * FROM reserva LIMIT 1;"
```

---

## 5. Checklist de Conformidade com o Enunciado

| Requisito | Status | Onde está implementado / documentado |
| :--- | :---: | :--- |
| **1. Aplicação com 4 funcionalidades** (agenda do dia, criar, cancelar, ocupação mensal), sem ORM e conectada só como `app_reservas` | OK | [conexao.py](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/backend/conexao.py), [repositorio.py](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/backend/repositorio.py), [main.py](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/backend/main.py) e `frontend/src/` |
| **2. Modelagem (≥ 5 tabelas, DER conceitual/lógico, 3FN, constraints, `ON DELETE`, `ENUM`/`DOMAIN`)** | OK | [01_schema.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/01_schema.sql) (6 tabelas) e [modelagem.md](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/docs/modelagem.md) |
| **3. Prevenção de sobreposição (`btree_gist` + `tstzrange` + `sem_conflito`)** | OK | [01_schema.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/01_schema.sql) (`EXCLUDE USING gist (sala_id WITH =, periodo WITH &&) WHERE (status = 'ATIVA')`) |
| **4. 2 Triggers (auditoria em `log_reserva` + regra de negócio)** | OK | [02_triggers.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/02_triggers.sql) (`trg_validar_reserva` e `trg_auditoria_reserva`) |
| **5. Functions (`criar_reserva`, `cancelar_reserva`, `taxa_ocupacao`) com `SECURITY DEFINER` e `RAISE EXCEPTION`** | OK | [03_functions.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/03_functions.sql) |
| **6. 2 Views (`v_agenda_dia`, `v_reservas_usuario`) + 1 `MATERIALIZED VIEW` (`mv_ocupacao_mensal`)** | OK | [04_views.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/04_views.sql) (+ views auxiliares `v_salas` e `v_usuarios`) |
| **7. Carga de dados com ≥ 10.000 reservas (`generate_series` + `random()`)** | OK | [06_seed.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/06_seed.sql) (**12.503 reservas**) |
| **8. 5 Consultas Analíticas (`JOIN`, `GROUP BY`/`HAVING`, subconsulta, `CTE`, `RANK() OVER`)** | OK | [07_consultas_e_indices.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/07_consultas_e_indices.sql) |
| **9. 2 Índices estratégicos + comparativo `EXPLAIN ANALYZE` antes/depois** | OK | [07_consultas_e_indices.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/07_consultas_e_indices.sql) e [desempenho.md](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/docs/desempenho.md) |
| **10. Concorrência em 2 sessões `psql` + Segurança com role `app_reservas`** | OK | [concorrencia.md](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/docs/concorrencia.md) e [05_roles.sql](file:///C:/Users/Artur/cdia/2026.2/BD/sistema-reservas/sql/05_roles.sql) |
| **11. Guia unificado para apresentação e avaliação oral** | OK | [Resumo.md](file:///C:/Users/Artur/cdia/2026.2/BD/Resumo.md) |
