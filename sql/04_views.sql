-- =============================================================================
-- 04_views.sql — Views Obrigatórias, Materialized View e Views Auxiliares
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
--   Obrigatórias:
--     1. v_agenda_dia        — agenda diária das salas (Funcionalidade 1)
--     2. v_reservas_usuario  — histórico e agenda futura por usuário (usando NOW())
--     3. mv_ocupacao_mensal  — ocupação mensal por sala (Funcionalidade 4)
--        + índice único para REFRESH MATERIALIZED VIEW CONCURRENTLY
--   Auxiliares somente leitura (para selects do frontend sem liberar tabelas):
--     4. v_salas             — lista de salas e recursos agregados
--     5. v_usuarios          — lista de usuários (sem coluna email)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. View: v_agenda_dia
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_agenda_dia AS
SELECT
    r.id AS reserva_id,
    s.id AS sala_id,
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.tipo AS sala_tipo,
    s.bloco,
    s.capacidade AS sala_capacidade,
    (lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE AS data_reserva,
    to_char(lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') AS hora_inicio,
    to_char(upper(r.periodo) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') AS hora_fim,
    lower(r.periodo) AS inicio,
    upper(r.periodo) AS fim,
    u.id AS usuario_id,
    u.nome AS usuario_nome,
    u.perfil AS usuario_perfil,
    r.qtd_participantes,
    r.finalidade,
    r.status,
    r.motivo_cancelamento
FROM reserva r
INNER JOIN sala s ON s.id = r.sala_id
INNER JOIN usuario u ON u.id = r.usuario_id;

-- -----------------------------------------------------------------------------
-- 2. View: v_reservas_usuario (classificação pelo horário exato NOW())
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_reservas_usuario AS
SELECT
    u.id AS usuario_id,
    u.nome AS usuario_nome,
    u.matricula,
    u.perfil,
    r.id AS reserva_id,
    s.id AS sala_id,
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.tipo AS sala_tipo,
    s.bloco,
    (lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE AS data_reserva,
    to_char(lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') AS hora_inicio,
    to_char(upper(r.periodo) AT TIME ZONE 'America/Sao_Paulo', 'HH24:MI') AS hora_fim,
    lower(r.periodo) AS inicio,
    upper(r.periodo) AS fim,
    (EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 60)::INT AS duracao_minutos,
    r.qtd_participantes,
    r.finalidade,
    r.status,
    r.motivo_cancelamento,
    CASE
        WHEN upper(r.periodo) <= NOW() THEN 'PASSADA'
        WHEN lower(r.periodo) <= NOW() THEN 'EM_ANDAMENTO'
        ELSE 'FUTURA'
    END AS situacao_temporal
FROM reserva r
INNER JOIN usuario u ON u.id = r.usuario_id
INNER JOIN sala s ON s.id = r.sala_id;

-- -----------------------------------------------------------------------------
-- 3. Materialized View: mv_ocupacao_mensal + Índice Único
-- -----------------------------------------------------------------------------
CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
SELECT
    s.id AS sala_id,
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.bloco,
    s.tipo,
    s.capacidade,
    date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE AS mes,
    COUNT(r.id)::INT AS total_reservas,
    ROUND(
        SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0),
        2
    ) AS horas_ocupadas,
    taxa_ocupacao(
        s.id,
        date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE
    ) AS taxa_ocupacao_pct
FROM sala s
INNER JOIN reserva r
    ON r.sala_id = s.id
   AND r.status IN ('ATIVA', 'CONCLUIDA')
GROUP BY
    s.id,
    s.codigo,
    s.nome,
    s.bloco,
    s.tipo,
    s.capacidade,
    date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE
ORDER BY mes DESC, s.codigo
WITH DATA;

-- Índice único necessário para REFRESH MATERIALIZED VIEW CONCURRENTLY.
CREATE UNIQUE INDEX uq_mv_ocupacao_mensal_sala_mes
    ON mv_ocupacao_mensal (sala_id, mes);

-- -----------------------------------------------------------------------------
-- 4. Views auxiliares somente leitura para dropdowns do frontend
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_salas AS
SELECT
    s.id,
    s.codigo,
    s.nome,
    s.bloco,
    s.tipo,
    s.capacidade,
    COALESCE(
        STRING_AGG(rec.nome || ' (' || sr.quantidade || ')', ' · ' ORDER BY rec.nome),
        'Sem recursos vinculados'
    ) AS recursos_resumo
FROM sala s
LEFT JOIN sala_recurso sr ON sr.sala_id = s.id
LEFT JOIN recurso rec ON rec.id = sr.recurso_id
GROUP BY s.id, s.codigo, s.nome, s.bloco, s.tipo, s.capacidade
ORDER BY s.codigo;

CREATE OR REPLACE VIEW v_usuarios AS
SELECT
    u.id,
    u.nome,
    u.matricula,
    u.perfil
FROM usuario u
ORDER BY u.nome;
