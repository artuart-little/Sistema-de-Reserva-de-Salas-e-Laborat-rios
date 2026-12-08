import subprocess
import sys
import time

CONTAINER = "postgres-reservas"
DB_NAME = "sistema_reservas"
DB_USER = "app_reservas"
DB_PASS = "app_reservas_123"
APP_A = "teste_concorrencia_a"
APP_B = "teste_concorrencia_b"


def verificar_container() -> None:
    res = subprocess.run(
        ["docker", "inspect", "-f", "{{.State.Running}}", CONTAINER],
        capture_output=True,
        text=True,
    )
    if res.returncode != 0 or res.stdout.strip() != "true":
        print(f"Erro: o container '{CONTAINER}' nao esta em execucao.")
        print("Suba o banco primeiro com: docker compose -f docker-compose.db.yml up -d --wait")
        sys.exit(1)


def encerrar_sessoes_anteriores() -> int:
    query = (
        "SELECT count(*) FROM ("
        "    SELECT pg_terminate_backend(pid) "
        "    FROM pg_stat_activity "
        "    WHERE datname = 'sistema_reservas' "
        "      AND usename = 'app_reservas' "
        "      AND ("
        f"          application_name IN ('{APP_A}', '{APP_B}', 'psql') "
        "          OR state LIKE 'idle in transaction%'"
        "      ) "
        "      AND pid <> pg_backend_pid()"
        ") t;"
    )
    res = subprocess.run(
        ["docker", "exec", CONTAINER, "psql", "-U", "postgres", "-d", DB_NAME, "-t", "-A", "-c", query],
        capture_output=True,
        text=True,
    )
    try:
        return int(res.stdout.strip())
    except ValueError:
        return 0


def buscar_dia_livre() -> str:
    query = (
        "SELECT g::DATE "
        "FROM generate_series(CURRENT_DATE + 10, CURRENT_DATE + 90, INTERVAL '1 day') AS g "
        "WHERE NOT EXISTS ("
        "    SELECT 1 FROM v_agenda_dia v "
        "    WHERE v.sala_id = 3 AND v.data_reserva = g::DATE AND v.status = 'ATIVA'"
        ") ORDER BY g LIMIT 1;"
    )
    res = subprocess.run(
        [
            "docker", "exec", "-e", f"PGPASSWORD={DB_PASS}", CONTAINER,
            "psql", "-U", DB_USER, "-d", DB_NAME, "-t", "-A", "-c", query,
        ],
        capture_output=True,
        text=True,
    )
    dia = res.stdout.strip()
    if res.returncode != 0 or not dia:
        print("Erro ao buscar data livre no banco:", res.stderr.strip())
        sys.exit(1)
    return dia


def gravar_no_container(caminho: str, conteudo: str) -> None:
    res = subprocess.run(
        ["docker", "exec", "-i", CONTAINER, "sh", "-c", f"cat > {caminho}"],
        input=conteudo.encode("utf-8"),
        capture_output=True,
    )
    if res.returncode != 0:
        print(f"Erro ao gravar {caminho}:", res.stderr.decode("utf-8", errors="ignore"))
        sys.exit(1)


def preparar_scripts_psql(dia: str) -> None:
    sessao_a = (
        r"\set PROMPT1 'SESSAO_A (app_reservas) => '" "\n"
        r"\echo '=== SESSAO A (Usuario #5 | Sala #3 SALA-A201) ==='" "\n"
        r"\echo ''" "\n"
        r"\set ECHO queries" "\n"
        "BEGIN;\n"
        f"SELECT criar_reserva(3, 5, '{dia} 14:00:00-03', '{dia} 16:00:00-03', 20, 'Concorrencia Sessao A');\n"
        r"\set ECHO none" "\n"
        r"\echo ''" "\n"
        r"\echo '>>> PRONTO! Transacao ABERTA na Sessao A.'" "\n"
        r"\echo '>>> Digite COMMIT; (bloqueia B com erro 23P01) ou ROLLBACK; (libera B):'" "\n"
    )

    sessao_b = (
        r"\set PROMPT1 'SESSAO_B (app_reservas) => '" "\n"
        r"\echo '=== SESSAO B (Usuario #6 | Sala #3 SALA-A201) ==='" "\n"
        r"\echo '>>> ESTA JANELA FICA BLOQUEADA NO LOCK AGUARDANDO A SESSAO A!'" "\n"
        r"\echo '>>> Va na janela SESSAO A e digite COMMIT; (ou ROLLBACK;) para destravar esta janela.'" "\n"
        r"\echo ''" "\n"
        r"\set ECHO queries" "\n"
        r"\timing on" "\n"
        "BEGIN;\n"
        f"SELECT criar_reserva(3, 6, '{dia} 15:00:00-03', '{dia} 17:00:00-03', 18, 'Concorrencia Sessao B');\n"
        r"\set ECHO none" "\n"
        r"\echo ''" "\n"
        r"\echo '>>> Se deu erro 23P01, digite ROLLBACK; | Se criou a reserva, digite COMMIT; (\\q para sair)'" "\n"
    )

    gravar_no_container("/tmp/sessao_a.sql", sessao_a)
    gravar_no_container("/tmp/sessao_b.sql", sessao_b)


def aguardar_sessao_a(timeout_s: float = 6.0) -> bool:
    query = (
        "SELECT state FROM pg_stat_activity "
        f"WHERE datname = 'sistema_reservas' AND application_name = '{APP_A}' LIMIT 1;"
    )
    inicio = time.monotonic()
    while time.monotonic() - inicio < timeout_s:
        res = subprocess.run(
            ["docker", "exec", CONTAINER, "psql", "-U", "postgres", "-d", DB_NAME, "-t", "-A", "-c", query],
            capture_output=True,
            text=True,
        )
        if res.stdout.strip() == "idle in transaction":
            return True
        time.sleep(0.2)
    return False


def abrir_terminal(titulo: str, arq_psqlrc: str, app_name: str) -> None:
    comando = (
        f"title {titulo} && "
        f"docker exec -it -e PGPASSWORD={DB_PASS} -e PSQLRC={arq_psqlrc} -e PGAPPNAME={app_name} "
        f"{CONTAINER} psql -U {DB_USER} -d {DB_NAME}"
    )
    subprocess.Popen(
        ["cmd.exe", "/c", comando],
        creationflags=subprocess.CREATE_NEW_CONSOLE,
    )


def main() -> None:
    verificar_container()

    encerradas = encerrar_sessoes_anteriores()
    if encerradas > 0:
        print(f"Encerradas {encerradas} sessao(oes) pendente(s) de testes anteriores.")

    dia = buscar_dia_livre()
    preparar_scripts_psql(dia)

    print(f"Abrindo SESSAO A e SESSAO B para Sala #3 (SALA-A201) no dia {dia}...")
    abrir_terminal("SESSAO A - app_reservas", "/tmp/sessao_a.sql", APP_A)

    if not aguardar_sessao_a():
        print("Aviso: a Sessao A demorou para abrir a transacao; abrindo Sessao B mesmo assim.")

    abrir_terminal("SESSAO B - app_reservas", "/tmp/sessao_b.sql", APP_B)

    print("Dois terminais abertos!")
    print("  1. Clique na janela SESSAO A e digite COMMIT; (gera erro 23P01 na B) ou ROLLBACK; (libera a B).")
    print("  2. A janela SESSAO B fica travada no lock de proposito ate voce responder na SESSAO A.")
    print("  3. Depois finalize a SESSAO B com ROLLBACK; ou COMMIT; e feche as janelas com \\q.")


if __name__ == "__main__":
    main()
