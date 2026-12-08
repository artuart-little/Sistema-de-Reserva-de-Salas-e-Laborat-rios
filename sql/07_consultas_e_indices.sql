\echo '=== PARTE A: 5 CONSULTAS ANALITICAS ==='

-- Consulta 1 (JOIN): salas, recursos e atendimentos por perfil
\echo ''
\echo '--- Consulta 1 (JOIN) ---'
SELECT
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.tipo AS tipo_sala,
    u.perfil AS perfil_usuario,
    COUNT(DISTINCT r.id) AS total_reservas_efetivas,
    ROUND(AVG(r.qtd_participantes), 1) AS media_participantes,
    STRING_AGG(DISTINCT rec.nome, ', ' ORDER BY rec.nome) AS recursos_disponiveis
FROM sala s
INNER JOIN sala_recurso sr ON sr.sala_id = s.id
INNER JOIN recurso rec ON rec.id = sr.recurso_id
INNER JOIN reserva r ON r.sala_id = s.id
INNER JOIN usuario u ON u.id = r.usuario_id
WHERE r.status IN ('ATIVA', 'CONCLUIDA')
GROUP BY s.codigo, s.nome, s.tipo, u.perfil
ORDER BY s.codigo, total_reservas_efetivas DESC
LIMIT 15;

-- Consulta 2 (GROUP BY + HAVING): salas com mais de 120 cancelamentos
\echo ''
\echo '--- Consulta 2 (GROUP BY + HAVING) ---'
SELECT
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.bloco,
    COUNT(r.id) AS total_cancelamentos
FROM sala s
INNER JOIN reserva r ON r.sala_id = s.id
WHERE r.status = 'CANCELADA'
GROUP BY s.id, s.codigo, s.nome, s.bloco
HAVING COUNT(r.id) > 120
ORDER BY total_cancelamentos DESC;

-- Consulta 3 (Subconsulta): usuários acima da média de reservas
\echo ''
\echo '--- Consulta 3 (Subconsulta) ---'
SELECT
    u.id AS usuario_id,
    u.nome AS usuario_nome,
    u.perfil,
    COUNT(r.id) AS reservas_efetivas
FROM usuario u
INNER JOIN reserva r ON r.usuario_id = u.id
WHERE r.status IN ('ATIVA', 'CONCLUIDA')
GROUP BY u.id, u.nome, u.perfil
HAVING COUNT(r.id) > (
    SELECT AVG(sub.total)
    FROM (
        SELECT COUNT(r2.id) AS total
        FROM reserva r2
        WHERE r2.status IN ('ATIVA', 'CONCLUIDA')
        GROUP BY r2.usuario_id
    ) AS sub
)
ORDER BY reservas_efetivas DESC;

-- Consulta 4 (CTE): consolidado dos últimos 3 meses por bloco e tipo
\echo ''
\echo '--- Consulta 4 (CTE) ---'
WITH reservas_recentes AS (
    SELECT
        date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE AS mes,
        s.bloco,
        s.tipo AS tipo_sala,
        EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0 AS duracao_horas
    FROM reserva r
    INNER JOIN sala s ON s.id = r.sala_id
    WHERE r.status IN ('ATIVA', 'CONCLUIDA')
      AND lower(r.periodo) >= ((date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
      AND lower(r.periodo) <  (date_trunc('month', CURRENT_DATE)::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
)
SELECT
    to_char(mes, 'YYYY-MM') AS mes_ref,
    bloco,
    tipo_sala,
    COUNT(*) AS reservas_efetivas,
    ROUND(SUM(duracao_horas), 2) AS horas_ocupadas
FROM reservas_recentes
GROUP BY mes, bloco, tipo_sala
ORDER BY mes DESC, bloco, tipo_sala;

-- Consulta 5 (Window Function): ranking de ocupação por tipo de sala
\echo ''
\echo '--- Consulta 5 (RANK OVER) ---'
WITH horas_por_sala AS (
    SELECT
        s.codigo AS sala_codigo,
        s.nome AS sala_nome,
        s.tipo AS tipo_sala,
        COUNT(r.id) AS reservas_efetivas,
        ROUND(
            COALESCE(
                SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0),
                0
            ),
            2
        ) AS horas_ocupadas
    FROM sala s
    LEFT JOIN reserva r
        ON r.sala_id = s.id
       AND r.status IN ('ATIVA', 'CONCLUIDA')
    GROUP BY s.id, s.codigo, s.nome, s.tipo
)
SELECT
    tipo_sala,
    RANK() OVER (PARTITION BY tipo_sala ORDER BY horas_ocupadas DESC) AS posicao_no_tipo,
    sala_codigo,
    sala_nome,
    reservas_efetivas,
    horas_ocupadas
FROM horas_por_sala
ORDER BY tipo_sala, posicao_no_tipo, sala_codigo;


\echo ''
\echo '=== PARTE B: INDICES E EXPLAIN ANALYZE ==='

DROP INDEX IF EXISTS idx_reserva_usuario_status;
DROP INDEX IF EXISTS idx_reserva_status_inicio;
ANALYZE reserva;

\echo ''
\echo '--- ANTES 1 (sem idx_reserva_usuario_status) ---'
EXPLAIN ANALYZE
SELECT id, sala_id, periodo, finalidade, motivo_cancelamento
FROM reserva
WHERE usuario_id = 5
  AND status = 'CANCELADA'
ORDER BY lower(periodo) DESC;

\echo ''
\echo '--- ANTES 2 (sem idx_reserva_status_inicio) ---'
EXPLAIN ANALYZE
SELECT id, sala_id, usuario_id, periodo, qtd_participantes
FROM reserva
WHERE status = 'CONCLUIDA'
  AND lower(periodo) >= ((CURRENT_DATE - INTERVAL '30 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
  AND lower(periodo) <  ((CURRENT_DATE - INTERVAL '26 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
ORDER BY lower(periodo);

-- Índice 1: filtro por usuário e status
CREATE INDEX idx_reserva_usuario_status
    ON reserva (usuario_id, status);

-- Índice 2: filtro por status e início do período
CREATE INDEX idx_reserva_status_inicio
    ON reserva (status, lower(periodo));

ANALYZE reserva;

\echo ''
\echo '--- DEPOIS 1 (com idx_reserva_usuario_status) ---'
EXPLAIN ANALYZE
SELECT id, sala_id, periodo, finalidade, motivo_cancelamento
FROM reserva
WHERE usuario_id = 5
  AND status = 'CANCELADA'
ORDER BY lower(periodo) DESC;

\echo ''
\echo '--- DEPOIS 2 (com idx_reserva_status_inicio) ---'
EXPLAIN ANALYZE
SELECT id, sala_id, usuario_id, periodo, qtd_participantes
FROM reserva
WHERE status = 'CONCLUIDA'
  AND lower(periodo) >= ((CURRENT_DATE - INTERVAL '30 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
  AND lower(periodo) <  ((CURRENT_DATE - INTERVAL '26 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
ORDER BY lower(periodo);
