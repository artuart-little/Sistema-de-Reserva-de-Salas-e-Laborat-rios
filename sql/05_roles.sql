-- 1. Role da aplicação
CREATE ROLE app_reservas WITH LOGIN PASSWORD 'app_reservas_123';

-- 2. Revogação de acesso direto
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_reservas;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, app_reservas;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, app_reservas;

REVOKE EXECUTE ON FUNCTION
    fn_validar_regra_reserva(),
    fn_auditar_reserva(),
    criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT, VARCHAR),
    cancelar_reserva(INT, INT, VARCHAR),
    taxa_ocupacao(INT, DATE)
FROM PUBLIC;

-- 3. Permissões
GRANT EXECUTE ON FUNCTION
    criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT, VARCHAR),
    cancelar_reserva(INT, INT, VARCHAR),
    taxa_ocupacao(INT, DATE)
TO app_reservas;

GRANT SELECT ON
    v_agenda_dia,
    v_reservas_usuario,
    mv_ocupacao_mensal,
    v_salas,
    v_usuarios
TO app_reservas;
