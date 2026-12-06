"""API HTTP mínima ("casca") em FastAPI + psycopg puro.

Princípios arquiteturais:
  - Sem ORM (proibido SQLAlchemy).
  - Pydantic usado EXCLUSIVAMENTE para tipagem estrutural básica (int, str):
    nenhum Field(gt=0), min_length ou validador customizado.
  - Todas as regras de negócio (conflito de horário, capacidade, duração,
    horário passado, motivo e permissão de cancelamento) são validadas
    integralmente no PostgreSQL.
  - Erros vindos do PostgreSQL (`psycopg.Error`) são repassados diretamente em
    JSON com status HTTP semântico (409 para conflito 23P01, 403 para 42501 e
    400 para violações de regra/check/formato).
"""

from typing import Optional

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
class NovaReservaEntrada(BaseModel):
    sala_id: int
    usuario_id: int
    inicio: str
    fim: str
    qtd_participantes: int
    finalidade: str


class CancelamentoEntrada(BaseModel):
    usuario_id: int
    motivo: str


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
        # exclusion_violation -> constraint sem_conflito (relançada em criar_reserva)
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
    sala_id: Optional[int] = Query(default=None, description="ID opcional da sala"),
) -> list[dict]:
    """Funcionalidade 1: lista a agenda de uma sala (ou de todas) em um dia via v_agenda_dia."""
    return repositorio.listar_agenda_dia(data_reserva=data, sala_id=sala_id)


@app.post("/reservas", status_code=201)
def criar_nova_reserva(dados: NovaReservaEntrada) -> dict:
    """Funcionalidade 2: cria reserva chamando a função criar_reserva(...) no PostgreSQL."""
    return repositorio.criar_reserva(
        sala_id=dados.sala_id,
        usuario_id=dados.usuario_id,
        inicio=dados.inicio,
        fim=dados.fim,
        qtd_participantes=dados.qtd_participantes,
        finalidade=dados.finalidade,
    )


@app.patch("/reservas/{reserva_id}/cancelar")
def cancelar_reserva_existente(
    reserva_id: int,
    dados: CancelamentoEntrada,
) -> dict:
    """Funcionalidade 3: cancela reserva chamando cancelar_reserva(...) no PostgreSQL."""
    return repositorio.cancelar_reserva(
        reserva_id=reserva_id,
        usuario_id=dados.usuario_id,
        motivo=dados.motivo,
    )


@app.get("/relatorios/ocupacao-mensal")
def obter_relatorio_ocupacao_mensal(
    mes: str = Query(..., description="Mês de referência (YYYY-MM ou YYYY-MM-DD)"),
) -> list[dict]:
    """Funcionalidade 4: retorna ocupação mensal por sala via mv_ocupacao_mensal."""
    return repositorio.listar_ocupacao_mensal(mes_referencia=mes)


# -----------------------------------------------------------------------------
# 3 Endpoints Auxiliares Somente Leitura para UI/Dropdowns (apenas sobre VIEWs)
# -----------------------------------------------------------------------------
@app.get("/salas")
def obter_salas() -> list[dict]:
    """Lista salas para selects via v_salas."""
    return repositorio.listar_salas()


@app.get("/usuarios")
def obter_usuarios() -> list[dict]:
    """Lista usuários (sem e-mail) para selects via v_usuarios."""
    return repositorio.listar_usuarios()


@app.get("/usuarios/{usuario_id}/reservas")
def obter_reservas_do_usuario(usuario_id: int) -> list[dict]:
    """Lista as 50 reservas mais recentes de um usuário via v_reservas_usuario."""
    return repositorio.listar_reservas_usuario(usuario_id=usuario_id)
