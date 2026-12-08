-- =============================================================================
-- Item 3.4 — 5 consultas analíticas + 2 índices com EXPLAIN ANALYZE antes/depois
-- NÃO roda no init. Executar depois do banco criado:
--   docker exec -i postgres-reservas psql -U postgres -d sistema_reservas < sql/consultas/consultas_e_indices.sql
-- Explicação de cada consulta e dos resultados: consultas/README.md
-- =============================================================================

-- [1] JOIN — próximos agendamentos com sala, recursos, usuário e cargo (6 tabelas)

SELECT
    age.id_agendamento,
    age.data_in,
    sala.tipo_sala,
    recurso_sala.projetor,
    recurso_sala.computador,
    perfil.first_name AS usuario,
    cargo.name AS cargo
FROM agendamento AS age
    INNER JOIN sala ON sala.id_sala = age.id_sala
    INNER JOIN recurso_sala ON recurso_sala.id = sala.id_recursos
    INNER JOIN perfil ON perfil.id_user = age.id_user
    INNER JOIN usuario ON usuario.id_user = age.id_user
    INNER JOIN cargo ON cargo.id_cargo = usuario.id_cargo
WHERE age.data_in > NOW()
ORDER BY age.data_in;

-- [2] GROUP BY + HAVING — usuários com mais de 300 cancelamentos
SELECT
    perfil.first_name AS usuario,
    COUNT(*) AS total_cancelados
FROM agendamento AS age
    INNER JOIN perfil ON perfil.id_user = age.id_user
WHERE age.status = 'CANCELADO'
GROUP BY perfil.first_name
HAVING COUNT(*) > 300
ORDER BY total_cancelados DESC;

-- [3] Subconsulta — salas com mais agendamentos ativos que a média das salas
SELECT
    id_sala,
    COUNT(*) AS total_agendamentos
FROM agendamento
WHERE status = 'ATIVO'
GROUP BY id_sala
HAVING COUNT(*) > (
    SELECT COUNT(*) / COUNT(DISTINCT id_sala) 
    FROM agendamento
    WHERE status = 'ATIVO'
)
ORDER BY total_agendamentos DESC;

-- [4] CTE — ativos e cancelados em cada um dos últimos 3 meses fechados
WITH ultimos_meses AS (
    SELECT
        date_trunc('month', data_in)::DATE AS mes,
        status
    FROM agendamento
    WHERE data_in >= date_trunc('month', CURRENT_DATE) - INTERVAL '3 months'
      AND data_in <  date_trunc('month', CURRENT_DATE)
)
SELECT mes, status, COUNT(*) AS total
FROM ultimos_meses
GROUP BY mes, status
ORDER BY mes, status;

-- [5] Window function — ranking das salas mais usadas dentro de cada tipo
SELECT
    sala.tipo_sala,
    sala.id_sala,
    COUNT(*) AS total_agendamentos,
    RANK() OVER (PARTITION BY sala.tipo_sala ORDER BY COUNT(*) DESC) AS posicao
FROM agendamento AS age
INNER JOIN sala ON sala.id_sala = age.id_sala
WHERE age.status = 'ATIVO'
GROUP BY sala.tipo_sala, sala.id_sala
ORDER BY sala.tipo_sala, posicao;


-- =============================================================================
-- Índices: EXPLAIN ANALYZE antes e depois
-- =============================================================================

-- Começa sem os índices, para medir o "antes"
DROP INDEX IF EXISTS idx_agendamento_sala;
DROP INDEX IF EXISTS idx_agendamento_usuario;

EXPLAIN ANALYZE
SELECT * FROM v_agenda_dia WHERE id_sala = 1 AND dia = CURRENT_DATE - 10;

EXPLAIN ANALYZE
SELECT COUNT(*) FROM agendamento WHERE id_user = 2151 AND status = 'ATIVO' AND data_in > NOW();

-- Cria os índices
CREATE INDEX idx_agendamento_sala ON agendamento (id_sala, data_in);
CREATE INDEX idx_agendamento_usuario ON agendamento (id_user, data_in);
ANALYZE agendamento;

EXPLAIN ANALYZE
SELECT * FROM v_agenda_dia WHERE id_sala = 1 AND dia = CURRENT_DATE - 10;

EXPLAIN ANALYZE
SELECT COUNT(*) FROM agendamento WHERE id_user = 2151 AND status = 'ATIVO' AND data_in > NOW();
