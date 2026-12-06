-- =============================================================================
-- 06_seed.sql — Carga Realista (~12.000 Reservas sem Colisão)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
--   1. 25 usuários, 15 salas em 3 blocos, 10 recursos e vínculos sala_recurso.
--   2. ~12.000 reservas históricas (CONCLUIDA / CANCELADA) geradas com
--      generate_series + random() sobre slots disjuntos (zero colisões com
--      sem_conflito), pausando apenas trg_auditoria_reserva no backfill para
--      manter log_reserva enxuto.
--   3. 12 reservas futuras de demonstração criadas via criar_reserva(...) e
--      2 cancelamentos via cancelar_reserva(...) já com auditoria ativa.
--   4. REFRESH MATERIALIZED VIEW CONCURRENTLY mv_ocupacao_mensal + ANALYZE.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Usuários (25 registros: 12 professores, 4 coordenadores, 4 técnicos, 5 alunos)
-- -----------------------------------------------------------------------------
INSERT INTO usuario (nome, email, matricula, perfil) VALUES
    ('Ana Carolina Mendes',     'ana.mendes@instituicao.edu.br',      'PROF-201901', 'PROFESSOR'),
    ('Bruno Henrique Costa',    'bruno.costa@instituicao.edu.br',     'PROF-201902', 'PROFESSOR'),
    ('Camila Oliveira Rocha',   'camila.rocha@instituicao.edu.br',    'PROF-201903', 'PROFESSOR'),
    ('Daniel Augusto Ferreira', 'daniel.ferreira@instituicao.edu.br', 'PROF-202004', 'PROFESSOR'),
    ('Eduarda Martins Lima',    'eduarda.lima@instituicao.edu.br',    'PROF-202005', 'PROFESSOR'),
    ('Felipe Barbosa Nunes',    'felipe.nunes@instituicao.edu.br',    'PROF-202006', 'PROFESSOR'),
    ('Gabriela Duarte Pires',   'gabriela.pires@instituicao.edu.br',  'PROF-202107', 'PROFESSOR'),
    ('Henrique Sales Moreira',  'henrique.moreira@instituicao.edu.br','PROF-202108', 'PROFESSOR'),
    ('Isabela Teixeira Moura',  'isabela.moura@instituicao.edu.br',   'PROF-202109', 'PROFESSOR'),
    ('João Pedro Cavalcante',   'joao.cavalcante@instituicao.edu.br', 'PROF-202210', 'PROFESSOR'),
    ('Karina Azevedo Cunha',    'karina.cunha@instituicao.edu.br',    'PROF-202211', 'PROFESSOR'),
    ('Lucas Monteiro Barros',   'lucas.barros@instituicao.edu.br',    'PROF-202212', 'PROFESSOR'),
    ('Carla Beatriz Nogueira',  'carla.nogueira@instituicao.edu.br',  'COORD-201801','COORDENADOR'),
    ('Marcos Vinícius Prado',   'marcos.prado@instituicao.edu.br',    'COORD-201802','COORDENADOR'),
    ('Patrícia Helena Gomes',   'patricia.gomes@instituicao.edu.br',  'COORD-201903','COORDENADOR'),
    ('Ricardo Almeida Tavares', 'ricardo.tavares@instituicao.edu.br', 'COORD-202004','COORDENADOR'),
    ('Diego Santana Lopes',     'diego.lopes@instituicao.edu.br',     'TEC-202101',  'TECNICO'),
    ('Fernanda Ribeiro Dias',   'fernanda.dias@instituicao.edu.br',   'TEC-202102',  'TECNICO'),
    ('Gustavo Araújo Freitas',  'gustavo.freitas@instituicao.edu.br', 'TEC-202203',  'TECNICO'),
    ('Renata Campos Correia',   'renata.correia@instituicao.edu.br',  'TEC-202204',  'TECNICO'),
    ('Amanda Cristina Vieira',  'amanda.vieira@instituicao.edu.br',   'ALU-2024001', 'ALUNO'),
    ('Caio Eduardo Batista',    'caio.batista@instituicao.edu.br',    'ALU-2024002', 'ALUNO'),
    ('Débora Fonseca Melo',     'debora.melo@instituicao.edu.br',     'ALU-2024003', 'ALUNO'),
    ('Enzo Gabriel Castro',     'enzo.castro@instituicao.edu.br',     'ALU-2024004', 'ALUNO'),
    ('Helena Vitória Cardoso',  'helena.cardoso@instituicao.edu.br',  'ALU-2025005', 'ALUNO');

-- -----------------------------------------------------------------------------
-- 2. Salas e Laboratórios (15 registros em 3 blocos)
-- -----------------------------------------------------------------------------
INSERT INTO sala (codigo, nome, bloco, tipo, capacidade) VALUES
    ('SALA-A101', 'Sala de Aula 101',                  'Bloco A', 'SALA_AULA',    45),
    ('SALA-A102', 'Sala de Aula 102',                  'Bloco A', 'SALA_AULA',    45),
    ('SALA-A201', 'Sala de Aula 201',                  'Bloco A', 'SALA_AULA',    50),
    ('SALA-A202', 'Sala de Aula 202',                  'Bloco A', 'SALA_AULA',    40),
    ('SALA-A203', 'Sala de Metodologias Ativas',       'Bloco A', 'SALA_AULA',    35),
    ('LAB-B101',  'Laboratório de Banco de Dados',     'Bloco B', 'LABORATORIO',  30),
    ('LAB-B102',  'Laboratório de Ciência de Dados',   'Bloco B', 'LABORATORIO',  30),
    ('LAB-B201',  'Laboratório de Redes e Segurança',  'Bloco B', 'LABORATORIO',  25),
    ('LAB-B202',  'Laboratório de Eletrônica Digital', 'Bloco B', 'LABORATORIO',  24),
    ('LAB-B203',  'Laboratório de Inteligência Artif.','Bloco B', 'LABORATORIO',  28),
    ('AUD-C001',  'Auditório Principal',               'Bloco C', 'AUDITORIO',   180),
    ('AUD-C002',  'Miniauditório de Seminários',       'Bloco C', 'AUDITORIO',    80),
    ('REUN-C101', 'Sala de Reunião da Coordenação',    'Bloco C', 'SALA_REUNIAO', 14),
    ('REUN-C102', 'Sala de Bancas e Defesas',          'Bloco C', 'SALA_REUNIAO', 18),
    ('REUN-C103', 'Sala de Projetos Interdisciplin.',  'Bloco C', 'SALA_REUNIAO', 12);

-- -----------------------------------------------------------------------------
-- 3. Recursos (10 tipos) e Associação N:M sala_recurso
-- -----------------------------------------------------------------------------
INSERT INTO recurso (nome, descricao) VALUES
    ('Projetor 4K',            'Projetor multimídia de alta definição montado no teto'),
    ('Computador Workstation', 'Estação de trabalho Linux/Windows com 32GB RAM'),
    ('Ar-condicionado Split',  'Climatização de alta capacidade'),
    ('Lousa Digital Interativa','Quadro interativo sensível ao toque 75 polegadas'),
    ('Quadro Branco',          'Quadro branco panorâmico de vidro'),
    ('Sistema de Som',         'Amplificador, caixas acústicas e microfones sem fio'),
    ('Bancada de Eletrônica',  'Bancada aterrada com fonte simétrica e multímetro'),
    ('Osciloscópio Digital',   'Osciloscópio de 4 canais 100 MHz'),
    ('Câmera de Videoconf.',   'Câmera PTZ 4K para transmissão e bancas híbridas'),
    ('Switch Gerenciável',     'Rack com switches e roteadores para prática de redes');

INSERT INTO sala_recurso (sala_id, recurso_id, quantidade) VALUES
    (1, 1, 1), (1, 3, 2), (1, 5, 1),
    (2, 1, 1), (2, 3, 2), (2, 5, 1),
    (3, 1, 1), (3, 3, 2), (3, 4, 1),
    (4, 1, 1), (4, 3, 1), (4, 5, 1),
    (5, 4, 1), (5, 3, 2), (5, 9, 1),
    (6, 1, 1), (6, 2, 30), (6, 3, 2), (6, 5, 1),
    (7, 1, 1), (7, 2, 30), (7, 3, 2), (7, 4, 1),
    (8, 1, 1), (8, 2, 25), (8, 3, 2), (8, 10, 4),
    (9, 1, 1), (9, 3, 2),  (9, 7, 12), (9, 8, 12),
    (10, 1, 1),(10, 2, 28),(10, 3, 2), (10, 4, 1),
    (11, 1, 2), (11, 3, 4), (11, 6, 1), (11, 9, 2),
    (12, 1, 1), (12, 3, 2), (12, 6, 1), (12, 9, 1),
    (13, 4, 1), (13, 3, 1), (13, 9, 1),
    (14, 1, 1), (14, 3, 1), (14, 9, 1), (14, 5, 1),
    (15, 3, 1), (15, 5, 1), (15, 2, 4);

-- -----------------------------------------------------------------------------
-- 4. Carga Histórica em Massa (~12.000 reservas sem colisão)
-- -----------------------------------------------------------------------------
SELECT setseed(0.42);

ALTER TABLE reserva DISABLE TRIGGER trg_auditoria_reserva;

WITH dias_passados AS (
    SELECT g::DATE AS dia
    FROM generate_series(
        ((NOW() AT TIME ZONE 'America/Sao_Paulo')::DATE - 220),
        ((NOW() AT TIME ZONE 'America/Sao_Paulo')::DATE - 1),
        INTERVAL '1 day'
    ) AS g
),
faixas_horarias AS (
    SELECT unnest(ARRAY[
        TIME '08:00',
        TIME '10:00',
        TIME '14:00',
        TIME '16:00',
        TIME '19:00'
    ]) AS hora_ini
),
slots_sorteados AS (
    SELECT
        s.id AS sala_id,
        s.tipo AS sala_tipo,
        s.capacidade,
        d.dia,
        f.hora_ini,
        random() AS r_ocupar,
        random() AS r_status,
        1 + floor(random() * 25)::INT AS usuario_id,
        (ARRAY[60, 90, 120, 120])[1 + floor(random() * 4)::INT] AS duracao_min,
        GREATEST(1, LEAST(s.capacidade, ceil(random() * s.capacidade)::INT)) AS qtd_participantes,
        (ARRAY[
            'Aula prática de graduação',
            'Aula teórica regular',
            'Monitoria orientada',
            'Oficina de projetos integradores',
            'Reunião de grupo de pesquisa',
            'Seminário temático',
            'Avaliação prática em laboratório',
            'Defesa de trabalho acadêmico',
            'Treinamento técnico de equipe',
            'Palestra aberta à comunidade'
        ])[1 + floor(random() * 10)::INT] AS finalidade,
        (ARRAY[
            'Reagendamento solicitado pela coordenação',
            'Alteração de cronograma da disciplina',
            'Imprevisto do docente responsável',
            'Atividade remarcada para outra data',
            'Manutenção preventiva de equipamento'
        ])[1 + floor(random() * 5)::INT] AS motivo_sorteado
    FROM sala s
    CROSS JOIN dias_passados d
    CROSS JOIN faixas_horarias f
),
slots_filtrados AS (
    SELECT *
    FROM slots_sorteados
    WHERE r_ocupar < CASE sala_tipo
        WHEN 'LABORATORIO'  THEN 0.86
        WHEN 'SALA_AULA'    THEN 0.80
        WHEN 'AUDITORIO'    THEN 0.65
        WHEN 'SALA_REUNIAO' THEN 0.58
    END
)
INSERT INTO reserva (
    sala_id,
    usuario_id,
    periodo,
    qtd_participantes,
    finalidade,
    status,
    motivo_cancelamento,
    criado_em,
    atualizado_em
)
SELECT
    sf.sala_id,
    sf.usuario_id,
    tstzrange(
        (sf.dia + sf.hora_ini) AT TIME ZONE 'America/Sao_Paulo',
        (sf.dia + sf.hora_ini + make_interval(mins => sf.duracao_min)) AT TIME ZONE 'America/Sao_Paulo',
        '[)'
    ) AS periodo,
    sf.qtd_participantes,
    sf.finalidade,
    CASE
        WHEN sf.r_status < 0.16 THEN 'CANCELADA'::status_reserva
        ELSE 'CONCLUIDA'::status_reserva
    END AS status,
    CASE
        WHEN sf.r_status < 0.16 THEN sf.motivo_sorteado
        ELSE NULL
    END AS motivo_cancelamento,
    ((sf.dia + sf.hora_ini) AT TIME ZONE 'America/Sao_Paulo') - INTERVAL '3 days' AS criado_em,
    ((sf.dia + sf.hora_ini) AT TIME ZONE 'America/Sao_Paulo') - INTERVAL '1 day'  AS atualizado_em
FROM slots_filtrados sf;

ALTER TABLE reserva ENABLE TRIGGER trg_auditoria_reserva;

-- -----------------------------------------------------------------------------
-- 5. Reservas Futuras de Demonstração (com auditoria ativa)
-- -----------------------------------------------------------------------------
DO $$
DECLARE
    v_amanha DATE := (NOW() AT TIME ZONE 'America/Sao_Paulo')::DATE + 1;
    v_res_cancelar_dono INT;
    v_res_cancelar_coord INT;
BEGIN
    -- Dia +1: agenda movimentada pronta para exibição na tela inicial
    PERFORM criar_reserva(6, 1, (v_amanha + TIME '08:00') AT TIME ZONE 'America/Sao_Paulo', (v_amanha + TIME '10:00') AT TIME ZONE 'America/Sao_Paulo', 24, 'Aula prática de PostgreSQL e Índices');
    PERFORM criar_reserva(6, 2, (v_amanha + TIME '10:00') AT TIME ZONE 'America/Sao_Paulo', (v_amanha + TIME '12:00') AT TIME ZONE 'America/Sao_Paulo', 22, 'Laboratório de Transações e Concorrência');
    PERFORM criar_reserva(7, 3, (v_amanha + TIME '14:00') AT TIME ZONE 'America/Sao_Paulo', (v_amanha + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', 25, 'Oficina de Análise de Dados');
    PERFORM criar_reserva(1, 4, (v_amanha + TIME '08:00') AT TIME ZONE 'America/Sao_Paulo', (v_amanha + TIME '10:00') AT TIME ZONE 'America/Sao_Paulo', 38, 'Aula de Modelagem Relacional');
    PERFORM criar_reserva(11, 13, (v_amanha + TIME '19:00') AT TIME ZONE 'America/Sao_Paulo', (v_amanha + TIME '21:00') AT TIME ZONE 'America/Sao_Paulo', 120, 'Palestra de Abertura da Semana de Computação');

    -- Dia +2 e Dia +3
    PERFORM criar_reserva(6, 2, ((v_amanha + 1) + TIME '08:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 1) + TIME '10:00') AT TIME ZONE 'America/Sao_Paulo', 20, 'Revisão de Triggers e Functions');
    PERFORM criar_reserva(8, 5, ((v_amanha + 1) + TIME '14:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 1) + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', 18, 'Prática de Segurança de Redes');
    SELECT reserva_id INTO v_res_cancelar_dono
    FROM criar_reserva(13, 1, ((v_amanha + 1) + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 1) + TIME '17:30') AT TIME ZONE 'America/Sao_Paulo', 10, 'Reunião de orientação de TCC');

    PERFORM criar_reserva(14, 6, ((v_amanha + 2) + TIME '14:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 2) + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', 12, 'Banca de qualificação de projeto');
    SELECT reserva_id INTO v_res_cancelar_coord
    FROM criar_reserva(9, 3, ((v_amanha + 2) + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 2) + TIME '18:00') AT TIME ZONE 'America/Sao_Paulo', 16, 'Montagem de circuitos digitais');

    -- Dia +3 e Dia +4
    PERFORM criar_reserva(10, 17, ((v_amanha + 3) + TIME '09:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 3) + TIME '11:00') AT TIME ZONE 'America/Sao_Paulo', 15, 'Manutenção assistida das estações GPU');
    PERFORM criar_reserva(15, 21, ((v_amanha + 3) + TIME '14:00') AT TIME ZONE 'America/Sao_Paulo', ((v_amanha + 3) + TIME '16:00') AT TIME ZONE 'America/Sao_Paulo', 8,  'Grupo de estudos de Banco de Dados');

    -- 2 cancelamentos de demonstração registrados em log_reserva
    PERFORM cancelar_reserva(v_res_cancelar_dono, 1, 'Reunião transferida para formato remoto');
    PERFORM cancelar_reserva(v_res_cancelar_coord, 13, 'Calibração programada dos osciloscópios do bloco B');
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. Atualização da Materialized View e Estatísticas do Planejador
-- -----------------------------------------------------------------------------
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_ocupacao_mensal;
ANALYZE;
