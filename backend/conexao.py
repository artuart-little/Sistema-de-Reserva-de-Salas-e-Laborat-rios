"""Conexão com o PostgreSQL usando psycopg puro e a role restrita app_reservas.

A aplicação nunca se conecta como superusuário (postgres) e não utiliza ORM.
Cada chamada a `obter_conexao()` devolve uma conexão configurada com
`row_factory=dict_row`, retornando linhas diretamente como dicionários prontos
para serialização em JSON.
"""

import os

import psycopg
from psycopg.rows import dict_row

DB_HOST = os.getenv("DB_HOST", "localhost")
DB_PORT = os.getenv("DB_PORT", "5432")
DB_NAME = os.getenv("DB_NAME", "sistema_reservas")
# Role restrita com permissão APENAS de SELECT nas views e EXECUTE nas funções.
DB_USER = os.getenv("DB_USER", "app_reservas")
DB_PASSWORD = os.getenv("DB_PASSWORD", "app_reservas_123")


def obter_conexao() -> psycopg.Connection:
    """Abre uma conexão PostgreSQL pronta para uso com context manager (`with`).

    No psycopg 3, usar `with obter_conexao() as conexao:` garante:
      - COMMIT automático ao sair sem erros;
      - ROLLBACK automático em caso de exceção;
      - fechamento garantido da conexão ao final do bloco.
    """
    return psycopg.connect(
        host=DB_HOST,
        port=DB_PORT,
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASSWORD,
        row_factory=dict_row,
    )
