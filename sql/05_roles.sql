-- =============================================================================
-- 05_roles.sql — Segurança e Princípio do Menor Privilégio (Role app_reservas)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
-- A aplicação conecta-se EXCLUSIVAMENTE com a role app_reservas.
-- Políticas aplicadas:
--   - Nenhum privilégio direto nas 6 tabelas base ou em suas sequences.
--   - Revogação explícita de EXECUTE de PUBLIC em todas as funções (no
--     PostgreSQL, funções novas nascem executáveis por PUBLIC por padrão).
--   - Permissão de EXECUTE apenas nas 3 funções de negócio (SECURITY DEFINER).
--   - Permissão de SELECT apenas nas views e materialized view (adicionadas
--     na Fase 3 após a criação de 04_views.sql).
-- =============================================================================

-- 1. Criação idempotente da role restrita da aplicação
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_reservas') THEN
        CREATE ROLE app_reservas
            LOGIN
            PASSWORD 'app_reservas_123'
            NOSUPERUSER
            NOCREATEDB
            NOCREATEROLE
            NOINHERIT;
    ELSE
        ALTER ROLE app_reservas
            WITH LOGIN
            PASSWORD 'app_reservas_123'
            NOSUPERUSER
            NOCREATEDB
            NOCREATEROLE
            NOINHERIT;
    END IF;
END;
$$;

-- 2. Bloqueio do schema, tabelas base e sequences
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_reservas;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, app_reservas;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, app_reservas;

-- 3. Revogação do EXECUTE padrão de PUBLIC em todas as funções
--    (fecha a brecha padrão do PostgreSQL tanto para funções de negócio quanto
--    para funções de trigger).
REVOKE ALL ON FUNCTION fn_validar_regra_reserva() FROM PUBLIC;
REVOKE ALL ON FUNCTION fn_auditar_reserva() FROM PUBLIC;
REVOKE ALL ON FUNCTION criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON FUNCTION cancelar_reserva(INT, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON FUNCTION taxa_ocupacao(INT, DATE) FROM PUBLIC;

-- 4. Concessão estrita de EXECUTE apenas nas 3 funções de negócio
GRANT EXECUTE ON FUNCTION criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT, VARCHAR) TO app_reservas;
GRANT EXECUTE ON FUNCTION cancelar_reserva(INT, INT, VARCHAR) TO app_reservas;
GRANT EXECUTE ON FUNCTION taxa_ocupacao(INT, DATE) TO app_reservas;

-- 5. Concessão de SELECT exclusivamente nas views e materialized view
--    (mantém bloqueio total sobre todas as 6 tabelas base).
GRANT SELECT ON
    v_agenda_dia,
    v_reservas_usuario,
    mv_ocupacao_mensal,
    v_salas,
    v_usuarios
TO app_reservas;
