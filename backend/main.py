"""API HTTP mínima ("casca") em FastAPI + psycopg puro.

Princípios arquiteturais:
  - Sem ORM (proibido SQLAlchemy).
  - Pydantic usado EXCLUSIVAMENTE para tipagem estrutural básica (int, str):
    nenhum Field(gt=0), min_length ou validador customizado.
  - Conecta como app_reservas: só EXECUTE nas functions e SELECT nas views.
  - Todas as regras de negócio (conflito de horário, limite de reservas,
    duração, turno, horário passado e permissão de cancelamento) são validadas
    integralmente no PostgreSQL.
  - Erros vindos do PostgreSQL (`psycopg.Error`) são repassados diretamente em
    JSON com status HTTP semântico (409 para conflito 23P01, 403 para 42501 e
    400 para violações de regra/check/formato).
"""

import psycopg
from fastapi import FastAPI, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel

try:
    from backend import repositorio
except ImportError:
    import repositorio

app = FastAPI(
    title="Sistema de Reserva de Salas e Laboratórios",
    description="API enxuta em FastAPI + psycopg puro conectada como app_reservas.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:5173",
        "http://127.0.0.1:5173",
    ],
    allow_methods=["*"],
    allow_headers=["*"],
)


# -----------------------------------------------------------------------------
# Modelos Pydantic Estruturais (sem validações de regra de negócio)
# -----------------------------------------------------------------------------
class NovoAgendamento(BaseModel):
    id_sala: int
    id_user: int
    data_in: str
    periodo: int


class Cancelamento(BaseModel):
    id_user: int


# -----------------------------------------------------------------------------
# Tratamento Global de Erros Vindos do PostgreSQL
# -----------------------------------------------------------------------------
@app.exception_handler(psycopg.Error)
def tratar_erro_postgresql(_request: Request, erro: psycopg.Error) -> JSONResponse:
    """Converte exceções do PostgreSQL em respostas JSON com a mensagem original."""
    codigo_sql = erro.sqlstate
    if not codigo_sql:
        codigo_sql = "ERRO_BD"

    mensagem = None
    if erro.diag is not None:
        mensagem = erro.diag.message_primary

    if not mensagem:
        linhas_erro = str(erro).strip().splitlines()
        if len(linhas_erro) > 0:
            mensagem = linhas_erro[0]
        else:
            mensagem = "Erro ao executar operação no PostgreSQL."

    # Mapeamento direto pelo SQLSTATE nativo do PostgreSQL (sem inspecionar texto)
    if codigo_sql == "23P01":
        # exclusion_violation -> constraint sem_conflito (EXCLUDE USING gist em agendamento)
        status_http = 409
    elif codigo_sql == "42501":
        # insufficient_privilege -> bloqueio da role app_reservas
        status_http = 403
    else:
        # P0001 (RAISE EXCEPTION), 23514 (CHECK), 23503 (FK), 22007/22P02 (formato)
        status_http = 400

    return JSONResponse(
        status_code=status_http,
        content={
            "detail": mensagem,
            "codigo_sql": codigo_sql,
        },
    )


# -----------------------------------------------------------------------------
# 4 Endpoints Principais do Enunciado
# -----------------------------------------------------------------------------
@app.get("/agenda")
def obter_agenda_dia(
    data: str = Query(..., description="Data no formato YYYY-MM-DD"),
    id_sala: int | None = None,
) -> list[dict]:
    """Funcionalidade 1: VIEW v_agenda_dia."""
    return repositorio.listar_agenda_dia(dia=data, id_sala=id_sala)


@app.post("/agendamentos", status_code=201)
def criar_agendamento(dados: NovoAgendamento) -> dict:
    """Funcionalidade 2: FUNCTION create_agendamento."""
    return repositorio.criar_agendamento(dados.id_sala, dados.id_user, dados.data_in, dados.periodo)


@app.patch("/agendamentos/{id_agendamento}/cancelar")
def cancelar_agendamento(id_agendamento: int, dados: Cancelamento) -> dict:
    """Funcionalidade 3: FUNCTION cancel_agendamento."""
    return repositorio.cancelar_agendamento(id_agendamento, dados.id_user)


@app.get("/relatorios/ocupacao-mensal")
def obter_relatorio_ocupacao_mensal(
    mes: str = Query(..., description="Mês de referência (YYYY-MM)"),
) -> list[dict]:
    """Funcionalidade 4: MATERIALIZED VIEW mv_ocupacao_mensal."""
    return repositorio.listar_ocupacao_mensal(mes)


# -----------------------------------------------------------------------------
# Endpoints Auxiliares da Interface
# -----------------------------------------------------------------------------
@app.get("/salas")
def obter_salas() -> list[dict]:
    """FUNCTION view_all_sala."""
    return repositorio.listar_salas()


@app.get("/usuarios")
def obter_usuarios() -> list[dict]:
    """FUNCTION view_all_user."""
    return repositorio.listar_usuarios()


@app.get("/usuarios/{id_user}/agendamentos")
def obter_agendamentos_do_usuario(id_user: int) -> list[dict]:
    """VIEW v_reservas_usuario."""
    return repositorio.listar_reservas_usuario(id_user)
