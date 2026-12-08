-- =============================================================================
-- SEED — dados de demonstração (rodar em banco novo: os ids começam em 1)
-- =============================================================================

-- 1. Recursos (ids 1, 2, 3)
INSERT INTO recurso_sala (quadro, projetor, computador, mesa, cadeira, carteira, ar_condicionado, lousa) VALUES
    (1, 1,  0,  1,   1, 40, 2, 1),   -- 1: sala de aula
    (1, 1, 30, 30,  30,  0, 2, 0),   -- 2: laboratório
    (0, 2,  1,  5, 150,  0, 4, 0);   -- 3: auditório

-- 2. Salas (ids 1 a 10)
INSERT INTO sala (tipo_sala, capacidade, id_recursos) VALUES
    ('SALA',        40, 1),
    ('SALA',        40, 1),
    ('SALA',        35, 1),
    ('SALA',        35, 1),
    ('LABORATORIO', 30, 2),
    ('LABORATORIO', 30, 2),
    ('LABORATORIO', 25, 2),
    ('LABORATORIO', 25, 2),
    ('AUDITORIO',  150, 3),
    ('AUDITORIO',  100, 3);

-- 3. Usuários (ids 1 a 8). Cargos: 1 ADMIN, 2 VIEW, 3 MODERADOR, 4 PROFESSOR
INSERT INTO usuario (id_cargo) VALUES (1), (3), (4), (4), (4), (4), (4), (2);

INSERT INTO perfil (id_user, first_name, surname, hash_senha, email) VALUES
    (1, 'Admin',     'Sistema', '123', 'admin@reservas.edu'),
    (2, 'Marta',     'Souza',   '123', 'marta@reservas.edu'),
    (3, 'Carlos',    'Lima',    '123', 'carlos@reservas.edu'),
    (4, 'Ana',       'Pereira', '123', 'ana@reservas.edu'),
    (5, 'Bruno',     'Costa',   '123', 'bruno@reservas.edu'),
    (6, 'Julia',     'Alves',   '123', 'julia@reservas.edu'),
    (7, 'Pedro',     'Rocha',   '123', 'pedro@reservas.edu'),
    (8, 'Visitante', 'Leitura', '123', 'visitante@reservas.edu');

-- 4. Histórico de ~11 mil agendamentos no passado
--    Combina (CROSS JOIN) todas as 10 salas x 365 dias x 4 horários = 14.600 horários,
--    e o WHERE random() < 0.75 mantém ~75% deles (cerca de 11 mil).
--    Os horários nunca se cruzam, então a constraint sem_conflito não reclama.
--    O trigger de validação é desligado só aqui, porque ele proíbe agendar no passado.
ALTER TABLE agendamento DISABLE TRIGGER trg_valida_agendamento;

INSERT INTO agendamento (id_sala, id_user, data_in, data_out, status)
SELECT
    sala.id_sala,
    3 + floor(random() * 5)::INT,                         -- um professor aleatório (ids 3 a 7)
    CURRENT_DATE - dia + horario.hora,                    -- início: "dia" dias atrás, na hora do horário
    CURRENT_DATE - dia + horario.hora + INTERVAL '2 hours',
    CASE WHEN random() < 0.15 THEN 'CANCELADO' ELSE 'ATIVO' END::status_agendamento  -- ~15% cancelados
FROM sala
CROSS JOIN generate_series(1, 365) AS dia
CROSS JOIN (VALUES (TIME '08:00'), (TIME '10:00'), (TIME '14:00'), (TIME '16:00')) AS horario(hora)
WHERE random() < 0.75;

ALTER TABLE agendamento ENABLE TRIGGER trg_valida_agendamento;

-- 5. Agendamentos futuros pela function (com o trigger ligado: passam por todas as regras)
SELECT create_agendamento(1, 3, CURRENT_DATE + 1 + TIME '08:00', 2);   -- Carlos, sala 1, 08-12h
SELECT create_agendamento(1, 4, CURRENT_DATE + 1 + TIME '14:00', 1);   -- Ana, sala 1, 14-16h
SELECT create_agendamento(5, 5, CURRENT_DATE + 1 + TIME '10:00', 1);   -- Bruno, lab 5, 10-12h
SELECT create_agendamento(9, 6, CURRENT_DATE + 2 + TIME '14:00', 1);   -- Julia, auditório 9, 14-16h

-- 6. Preenche a materialized view e atualiza as estatísticas usadas pelo planejador
REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
ANALYZE;
