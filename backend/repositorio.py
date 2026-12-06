"""Camada de acesso ao PostgreSQL com SQL parametrizado puro (sem ORM).

Regras desta camada:
  - Nenhuma validação de regra de negócio é feita em Python.
  - Nenhum comando acessa diretamente as 6 tabelas base (bloqueadas para app_reservas).
  - Todas as leituras consultam VIEWs / MATERIALIZED VIEW e todas as escritas
    chamam FUNCTIONs SECURITY DEFINER no PostgreSQL.
  - Todas as operações usam `with obter_conexao() as conexao:` para commit/rollback
    e fechamento limpos da conexão.
"""

from decimal import Decimal
from typing import Optional

try:
    from backend.conexao import obter_conexao
except ImportError:
    from conexao import obter_conexao


def normalizar_linha(linha: dict) -> dict:
    """Converte valores Decimal (NUMERIC do PostgreSQL) para float p/ JSON."""
    resultado = {}
    for chave, valor in linha.items():
        if isinstance(valor, Decimal):
            resultado[chave] = float(valor)
        else:
            resultado[chave] = valor
    return resultado


def normalizar_lista(linhas: list[dict]) -> list[dict]:
    """Aplica `normalizar_linha` sobre uma lista de registros do cursor."""
    lista_normalizada = []
    for linha in linhas:
        lista_normalizada.append(normalizar_linha(linha))
    return lista_normalizada


# -----------------------------------------------------------------------------
# 4 Operações Principais do Enunciado
# -----------------------------------------------------------------------------
def listar_agenda_dia(
    data_reserva: str,
    sala_id: Optional[int] = None,
) -> list[dict]:
    """Funcionalidade 1: lista a agenda de um dia (todas as salas ou 1 sala) via v_agenda_dia."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            if sala_id is not None:
                cursor.execute(
                    """
                    SELECT *
                    FROM v_agenda_dia
                    WHERE data_reserva = %s::DATE
                      AND sala_id = %s
                    ORDER BY hora_inicio, sala_codigo
                    """,
                    (data_reserva, sala_id),
                )
            else:
                cursor.execute(
                    """
                    SELECT *
                    FROM v_agenda_dia
                    WHERE data_reserva = %s::DATE
                    ORDER BY hora_inicio, sala_codigo
                    """,
                    (data_reserva,),
                )
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


def criar_reserva(
    sala_id: int,
    usuario_id: int,
    inicio: str,
    fim: str,
    qtd_participantes: int,
    finalidade: str,
) -> dict:
    """Funcionalidade 2: cria reserva chamando a função transacional criar_reserva(...)."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT *
                FROM criar_reserva(
                    %s::INT,
                    %s::INT,
                    %s::TIMESTAMPTZ,
                    %s::TIMESTAMPTZ,
                    %s::INT,
                    %s::VARCHAR
                )
                """,
                (sala_id, usuario_id, inicio, fim, qtd_participantes, finalidade),
            )
            linha = cursor.fetchone()
    return normalizar_linha(linha)


def cancelar_reserva(
    reserva_id: int,
    usuario_id: int,
    motivo: str,
) -> dict:
    """Funcionalidade 3: cancela reserva chamando a função transacional cancelar_reserva(...)."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT *
                FROM cancelar_reserva(
                    %s::INT,
                    %s::INT,
                    %s::VARCHAR
                )
                """,
                (reserva_id, usuario_id, motivo),
            )
            linha = cursor.fetchone()
    return normalizar_linha(linha)


def listar_ocupacao_mensal(mes_referencia: str) -> list[dict]:
    """Funcionalidade 4: consulta o relatório mensal na materialized view mv_ocupacao_mensal.

    Aceita tanto 'YYYY-MM' (vindo do <input type="month">) quanto 'YYYY-MM-DD'.
    """
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT *
                FROM mv_ocupacao_mensal
                WHERE mes = to_date(substring(%s FROM 1 FOR 7), 'YYYY-MM')
                ORDER BY taxa_ocupacao_pct DESC, sala_codigo
                """,
                (mes_referencia,),
            )
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


# -----------------------------------------------------------------------------
# Consultas Auxiliares Somente Leitura para UI/Dropdowns (100% sobre VIEWs)
# -----------------------------------------------------------------------------
def listar_salas() -> list[dict]:
    """Lista salas e resumo de recursos a partir de v_salas."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute("SELECT * FROM v_salas ORDER BY codigo")
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


def listar_usuarios() -> list[dict]:
    """Lista usuários (sem e-mail) a partir de v_usuarios."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute("SELECT * FROM v_usuarios ORDER BY nome")
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


def listar_reservas_usuario(usuario_id: int) -> list[dict]:
    """Lista as 50 reservas mais recentes de um usuário a partir de v_reservas_usuario."""
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT *
                FROM v_reservas_usuario
                WHERE usuario_id = %s
                ORDER BY inicio DESC
                LIMIT 50
                """,
                (usuario_id,),
            )
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)
