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

app = FastAPI(title="Sistema de Reserva de Salas e Laboratórios")

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:5173",
        "http://127.0.0.1:5173",
    ],
    allow_methods=["*"],
    allow_headers=["*"],
)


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


@app.exception_handler(psycopg.Error)
def tratar_erro_postgresql(_request: Request, erro: psycopg.Error) -> JSONResponse:
    codigo_sql = erro.sqlstate or "ERRO_BD"

    mensagem = None
    if erro.diag is not None:
        mensagem = erro.diag.message_primary

    if not mensagem:
        linhas_erro = str(erro).strip().splitlines()
        mensagem = linhas_erro[0] if linhas_erro else "Erro ao executar operação no PostgreSQL."

    # 23P01: conflito de horário | 42501: sem permissão | demais: erro de validação
    if codigo_sql == "23P01":
        status_http = 409
    elif codigo_sql == "42501":
        status_http = 403
    else:
        status_http = 400

    return JSONResponse(
        status_code=status_http,
        content={
            "detail": mensagem,
            "codigo_sql": codigo_sql,
        },
    )


@app.get("/agenda")
def obter_agenda_dia(
    data: str = Query(..., description="Data no formato YYYY-MM-DD"),
    sala_id: Optional[int] = Query(default=None),
) -> list[dict]:
    return repositorio.listar_agenda_dia(data_reserva=data, sala_id=sala_id)


@app.post("/reservas", status_code=201)
def criar_nova_reserva(dados: NovaReservaEntrada) -> dict:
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
    return repositorio.cancelar_reserva(
        reserva_id=reserva_id,
        usuario_id=dados.usuario_id,
        motivo=dados.motivo,
    )


@app.get("/relatorios/ocupacao-mensal")
def obter_relatorio_ocupacao_mensal(
    mes: str = Query(..., description="Mês no formato YYYY-MM"),
) -> list[dict]:
    return repositorio.listar_ocupacao_mensal(mes_referencia=mes)


@app.get("/salas")
def obter_salas() -> list[dict]:
    return repositorio.listar_salas()


@app.get("/usuarios")
def obter_usuarios() -> list[dict]:
    return repositorio.listar_usuarios()


@app.get("/usuarios/{usuario_id}/reservas")
def obter_reservas_do_usuario(usuario_id: int) -> list[dict]:
    return repositorio.listar_reservas_usuario(usuario_id=usuario_id)
