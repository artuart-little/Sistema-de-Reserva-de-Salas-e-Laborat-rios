-- =============================================================================
-- 07_consultas_e_indices.sql — 5 Consultas Analíticas e Benchmark de Índices
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
-- IMPORTANTE: Este script NÃO é montado no /docker-entrypoint-initdb.d/.
-- Ele é executado sob demanda para:
--   Parte A) Demonstrar as 5 consultas analíticas obrigatórias (JOIN múltiplo,
--            GROUP BY/HAVING, subconsulta, CTE e window function RANK() OVER).
--   Parte B) Comparar EXPLAIN (ANALYZE, BUFFERS) ANTES e DEPOIS da criação dos
--            2 índices B-Tree estratégicos (cobrindo padrões de acesso NÃO
--            atendidos pelo índice GiST parcial da constraint sem_conflito).
--
-- Execução via Docker:
--   Get-Content .\sql\07_consultas_e_indices.sql | docker exec -i postgres-reservas psql -U postgres -d sistema_reservas
-- =============================================================================

\echo '========================================================================='
\echo 'PARTE A — 5 CONSULTAS ANALITICAS DOCUMENTADAS'
\echo '========================================================================='

-- -----------------------------------------------------------------------------
-- Consulta 1 (JOIN múltiplo entre 5 tabelas)
-- Objetivo: Exibir o perfil de atendimento das salas ativas cruzando sala,
--           recursos alocados (sala_recurso + recurso), reservas efetivas
--           (ATIVA/CONCLUIDA) e perfil dos usuários solicitantes.
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- [Consulta 1] JOIN multiplo: Salas, recursos e atendimentos por perfil ---'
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

-- -----------------------------------------------------------------------------
-- Consulta 2 (GROUP BY + HAVING)
-- Objetivo: Identificar salas com grande volume histórico (>= 500 reservas)
--           cuja taxa de cancelamento supera 15%, apoiando ações de gestão.
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- [Consulta 2] GROUP BY + HAVING: Salas com alta demanda e taxa de cancelamento > 15% ---'
SELECT
    s.codigo AS sala_codigo,
    s.nome AS sala_nome,
    s.bloco,
    COUNT(r.id) AS total_reservas,
    COUNT(*) FILTER (WHERE r.status = 'CANCELADA') AS total_canceladas,
    ROUND(
        (COUNT(*) FILTER (WHERE r.status = 'CANCELADA')::NUMERIC / COUNT(r.id)) * 100.0,
        2
    ) AS taxa_cancelamento_pct
FROM sala s
INNER JOIN reserva r ON r.sala_id = s.id
GROUP BY s.id, s.codigo, s.nome, s.bloco
HAVING COUNT(r.id) >= 500
   AND (COUNT(*) FILTER (WHERE r.status = 'CANCELADA')::NUMERIC / COUNT(r.id)) * 100.0 > 15.0
ORDER BY taxa_cancelamento_pct DESC, total_reservas DESC;

-- -----------------------------------------------------------------------------
-- Consulta 3 (Subconsulta)
-- Objetivo: Listar usuários ativos cujo volume total de horas efetivamente
--           reservadas supera a média geral de horas por usuário ativo.
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- [Consulta 3] Subconsulta: Usuarios acima da media geral de horas reservadas ---'
SELECT
    u.id AS usuario_id,
    u.nome AS usuario_nome,
    u.perfil,
    COUNT(r.id) AS reservas_efetivas,
    ROUND(
        SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0),
        2
    ) AS total_horas
FROM usuario u
INNER JOIN reserva r ON r.usuario_id = u.id
WHERE r.status IN ('ATIVA', 'CONCLUIDA')
GROUP BY u.id, u.nome, u.perfil
HAVING SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0) > (
    SELECT AVG(sub.horas_usuario)
    FROM (
        SELECT
            r2.usuario_id,
            SUM(EXTRACT(EPOCH FROM (upper(r2.periodo) - lower(r2.periodo))) / 3600.0) AS horas_usuario
        FROM reserva r2
        WHERE r2.status IN ('ATIVA', 'CONCLUIDA')
        GROUP BY r2.usuario_id
    ) AS sub
)
ORDER BY total_horas DESC;

-- -----------------------------------------------------------------------------
-- Consulta 4 (CTE — WITH)
-- Objetivo: Consolidar mês a mês o total de reservas, horas efetivas e taxa de
--           cancelamento por bloco e tipo de sala nos últimos 3 meses completos.
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- [Consulta 4] CTE (WITH): Consolidado mensal por bloco e tipo de sala ---'
WITH base_mensal AS (
    SELECT
        date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Sao_Paulo')::DATE AS mes,
        s.bloco,
        s.tipo AS tipo_sala,
        r.status,
        EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0 AS duracao_horas
    FROM reserva r
    INNER JOIN sala s ON s.id = r.sala_id
    WHERE lower(r.periodo) >= ((date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
      AND lower(r.periodo) <  (date_trunc('month', CURRENT_DATE)::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
),
resumo_bloco AS (
    SELECT
        mes,
        bloco,
        tipo_sala,
        COUNT(*) AS total_reservas,
        COUNT(*) FILTER (WHERE status = 'CANCELADA') AS canceladas,
        ROUND(COALESCE(SUM(duracao_horas) FILTER (WHERE status IN ('ATIVA', 'CONCLUIDA')), 0), 2) AS horas_efetivas
    FROM base_mensal
    GROUP BY mes, bloco, tipo_sala
)
SELECT
    to_char(mes, 'YYYY-MM') AS mes_ref,
    bloco,
    tipo_sala,
    total_reservas,
    horas_efetivas,
    ROUND((canceladas::NUMERIC / NULLIF(total_reservas, 0)) * 100.0, 2) AS taxa_cancelamento_pct
FROM resumo_bloco
ORDER BY mes DESC, bloco, tipo_sala;

-- -----------------------------------------------------------------------------
-- Consulta 5 (Window Function — RANK() OVER + SUM() OVER)
-- Objetivo: Ranquear as salas mais ocupadas dentro de cada tipo_sala e calcular
--           sua participação percentual no total de horas daquele tipo.
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- [Consulta 5] Window Function (RANK() OVER): Ranking de ocupacao por tipo de sala ---'
WITH horas_por_sala AS (
    SELECT
        s.id AS sala_id,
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
    horas_ocupadas,
    ROUND(
        (horas_ocupadas / NULLIF(SUM(horas_ocupadas) OVER (PARTITION BY tipo_sala), 0)) * 100.0,
        2
    ) AS participacao_no_tipo_pct
FROM horas_por_sala
ORDER BY tipo_sala, posicao_no_tipo, sala_codigo;


\echo ''
\echo '========================================================================='
\echo 'PARTE B — BENCHMARK REPRODUZIVEL DE 2 INDICES B-TREE (EXPLAIN ANALYZE)'
\echo '========================================================================='
\echo 'Contexto: A constraint sem_conflito cria apenas um indice GiST PARCIAL'
\echo 'em (sala_id, periodo) WHERE (status = ATIVA). Portanto, consultas por'
\echo 'usuario_id ou por faixas temporais de reservas historicas (CONCLUIDA /'
\echo 'CANCELADA) nao se beneficiam daquele indice e sofrem Seq Scan.'

-- Garante estado limpo antes da medição "ANTES"
DROP INDEX IF EXISTS idx_reserva_usuario_status;
DROP INDEX IF EXISTS idx_reserva_status_inicio;
ANALYZE reserva;

\echo ''
\echo '--- [ANTES 1] Sem idx_reserva_usuario_status: historico de cancelamentos de um usuario ---'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id, periodo, finalidade, motivo_cancelamento
FROM reserva
WHERE usuario_id = 5
  AND status = 'CANCELADA'
ORDER BY lower(periodo) DESC;

\echo ''
\echo '--- [ANTES 2] Sem idx_reserva_status_inicio: reservas CONCLUIDAS em janela de 4 dias ---'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id, usuario_id, periodo, qtd_participantes
FROM reserva
WHERE status = 'CONCLUIDA'
  AND lower(periodo) >= ((CURRENT_DATE - INTERVAL '30 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
  AND lower(periodo) <  ((CURRENT_DATE - INTERVAL '26 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
ORDER BY lower(periodo);

\echo ''
\echo '--- Criando os 2 indices B-Tree estrategicos e atualizando estatisticas ---'
-- Índice 1: acelera filtros por usuário e status (v_reservas_usuario e
-- auditoria/histórico por solicitante).
CREATE INDEX idx_reserva_usuario_status
    ON reserva (usuario_id, status);

-- Índice 2: usa a expressão IMMUTABLE lower(periodo) combinada a status para
-- acelerar recortes temporais de reservas históricas (CONCLUIDA / CANCELADA)
-- e eliminar a etapa de Sort quando ordenado por lower(periodo).
CREATE INDEX idx_reserva_status_inicio
    ON reserva (status, lower(periodo));

ANALYZE reserva;

\echo ''
\echo '--- [DEPOIS 1] Com idx_reserva_usuario_status: historico de cancelamentos de um usuario ---'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id, periodo, finalidade, motivo_cancelamento
FROM reserva
WHERE usuario_id = 5
  AND status = 'CANCELADA'
ORDER BY lower(periodo) DESC;

\echo ''
\echo '--- [DEPOIS 2] Com idx_reserva_status_inicio: reservas CONCLUIDAS em janela de 4 dias ---'
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id, usuario_id, periodo, qtd_participantes
FROM reserva
WHERE status = 'CONCLUIDA'
  AND lower(periodo) >= ((CURRENT_DATE - INTERVAL '30 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
  AND lower(periodo) <  ((CURRENT_DATE - INTERVAL '26 days')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
ORDER BY lower(periodo);
