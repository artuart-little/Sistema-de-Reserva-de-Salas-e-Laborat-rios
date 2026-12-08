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