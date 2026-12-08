"""Acesso ao PostgreSQL com SQL puro (sem ORM), conectado como app_reservas.

A role app_reservas não enxerga nenhuma tabela. Aqui só aparecem:
  - FUNCTIONs (EXECUTE): create_agendamento, cancel_agendamento, view_all_sala, view_all_user;
  - VIEWs (SELECT) exigidas pelo enunciado: v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal.
Nenhuma regra de negócio é validada em Python: quem valida é o banco.
"""

try:
    from backend.conexao import obter_conexao
except ImportError:
    from conexao import obter_conexao


def _consultar(sql: str, params: tuple = ()) -> list[dict]:
    with obter_conexao() as conexao:
        return conexao.execute(sql, params).fetchall()


def _chamar_funcao(sql: str, params: tuple = ()):
    """Chama uma function que devolve JSON {success, detail, data} e retorna só `data`."""
    linha = _consultar(sql, params)[0]
    return linha["resultado"]["data"]


# Funcionalidade 1: agenda do dia (VIEW v_agenda_dia)
def listar_agenda_dia(dia: str, id_sala: int | None = None) -> list[dict]:
    return _consultar(
        """
        SELECT * FROM v_agenda_dia
        WHERE dia = %s::DATE
          AND (%s::INT IS NULL OR id_sala = %s::INT)
        ORDER BY hora_inicio, id_sala
        """,
        (dia, id_sala, id_sala),
    )


# Funcionalidade 2: criar reserva (FUNCTION create_agendamento)
def criar_agendamento(id_sala: int, id_user: int, data_in: str, periodo: int) -> dict:
    return _chamar_funcao(
        "SELECT create_agendamento(%s, %s, %s::TIMESTAMPTZ, %s) AS resultado",
        (id_sala, id_user, data_in, periodo),
    )


# Funcionalidade 3: cancelar reserva (FUNCTION cancel_agendamento)
def cancelar_agendamento(id_agendamento: int, id_user: int) -> dict:
    return _chamar_funcao(
        "SELECT cancel_agendamento(%s, %s) AS resultado",
        (id_agendamento, id_user),
    )


# Funcionalidade 4: ocupação mensal (MATERIALIZED VIEW mv_ocupacao_mensal)
def listar_ocupacao_mensal(mes: str) -> list[dict]:
    """`mes` no formato YYYY-MM (valor do <input type="month">)."""
    return _consultar(
        """
        SELECT id_sala,
               tipo_sala,
               mes,
               total_agendamentos,
               EXTRACT(EPOCH FROM horas_ocupadas)::FLOAT / 3600 AS horas_ocupadas,
               taxa_ocupacao::FLOAT AS taxa_ocupacao
        FROM mv_ocupacao_mensal
        WHERE mes = to_date(%s, 'YYYY-MM')
        ORDER BY taxa_ocupacao DESC, id_sala
        """,
        (mes,),
    )


# Auxiliares da interface (selects e histórico)
def listar_salas() -> list[dict]:
    return _chamar_funcao("SELECT view_all_sala() AS resultado") or []


def listar_usuarios() -> list[dict]:
    return _chamar_funcao("SELECT view_all_user() AS resultado") or []


def listar_reservas_usuario(id_user: int) -> list[dict]:
    return _consultar(
        """
        SELECT * FROM v_reservas_usuario
        WHERE id_user = %s
        ORDER BY data_in DESC
        LIMIT 50
        """,
        (id_user,),
    )
