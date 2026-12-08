from decimal import Decimal
from typing import Optional

try:
    from backend.conexao import obter_conexao
except ImportError:
    from conexao import obter_conexao


def normalizar_linha(linha: dict) -> dict:
    resultado = {}
    for chave, valor in linha.items():
        if isinstance(valor, Decimal):
            resultado[chave] = float(valor)
        else:
            resultado[chave] = valor
    return resultado


def normalizar_lista(linhas: list[dict]) -> list[dict]:
    return [normalizar_linha(linha) for linha in linhas]


def listar_agenda_dia(
    data_reserva: str,
    sala_id: Optional[int] = None,
) -> list[dict]:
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
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT criar_reserva(
                    %s::INT,
                    %s::INT,
                    %s::TIMESTAMPTZ,
                    %s::TIMESTAMPTZ,
                    %s::INT,
                    %s::VARCHAR
                ) AS reserva_id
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
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute(
                """
                SELECT cancelar_reserva(
                    %s::INT,
                    %s::INT,
                    %s::VARCHAR
                ) AS reserva_id
                """,
                (reserva_id, usuario_id, motivo),
            )
            linha = cursor.fetchone()
    return normalizar_linha(linha)


def listar_ocupacao_mensal(mes_referencia: str) -> list[dict]:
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


def listar_salas() -> list[dict]:
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute("SELECT * FROM v_salas ORDER BY codigo")
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


def listar_usuarios() -> list[dict]:
    with obter_conexao() as conexao:
        with conexao.cursor() as cursor:
            cursor.execute("SELECT * FROM v_usuarios ORDER BY nome")
            linhas = cursor.fetchall()
    return normalizar_lista(linhas)


def listar_reservas_usuario(usuario_id: int) -> list[dict]:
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
