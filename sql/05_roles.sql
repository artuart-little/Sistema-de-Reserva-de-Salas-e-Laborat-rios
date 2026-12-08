-- =============================================================================
-- 05_roles.sql — Segurança e Princípio do Menor Privilégio (Role app_reservas)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
-- A aplicação conecta-se exclusivamente com a role app_reservas:
--   - Sem acesso direto às 6 tabelas base e suas sequences.
--   - EXECUTE apenas nas 3 funções de negócio (SECURITY DEFINER).
--   - SELECT apenas nas views e na materialized view.
-- =============================================================================

-- 1. Criação da role restrita da aplicação (no PostgreSQL, já nasce sem
--    SUPERUSER, sem CREATEDB e sem CREATEROLE por padrão)
CREATE ROLE app_reservas WITH LOGIN PASSWORD 'app_reservas_123';

-- 2. Bloqueio do schema, tabelas base, sequences e funções para PUBLIC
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

-- 3. Concessão estrita de EXECUTE apenas nas 3 funções de negócio
GRANT EXECUTE ON FUNCTION
    criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT, VARCHAR),
    cancelar_reserva(INT, INT, VARCHAR),
    taxa_ocupacao(INT, DATE)
TO app_reservas;

-- 4. Concessão de SELECT exclusivamente nas views e na materialized view
GRANT SELECT ON
    v_agenda_dia,
    v_reservas_usuario,
    mv_ocupacao_mensal,
    v_salas,
    v_usuarios
TO app_reservas;
