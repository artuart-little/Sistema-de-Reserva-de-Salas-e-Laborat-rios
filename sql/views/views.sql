-- ## AGENDA DO DIA (funcionalidade 1)
-- Uso: SELECT * FROM v_agenda_dia WHERE id_sala = 1 AND dia = '2026-12-08' ORDER BY hora_inicio;
CREATE VIEW v_agenda_dia AS
SELECT
    age.id_agendamento,
    age.id_sala,
    sala.tipo_sala,
    age.data_in::DATE AS dia,
    age.data_in::TIME AS hora_inicio,
    age.data_out::TIME AS hora_fim,
    CASE WHEN age.data_in::TIME < '13:00' THEN 1 ELSE 2 END AS turno,
    age.id_user,
    perfil.first_name AS usuario,
    age.status
FROM agendamento AS age
INNER JOIN sala ON sala.id_sala = age.id_sala
INNER JOIN perfil ON perfil.id_user = age.id_user;

-- ## AGENDAMENTOS POR USUÁRIO
-- Uso: SELECT * FROM v_reservas_usuario WHERE id_user = 3 AND situacao = 'FUTURO';
CREATE VIEW v_reservas_usuario AS
SELECT
    age.id_user,
    perfil.first_name AS usuario,
    age.id_agendamento,
    age.id_sala,
    sala.tipo_sala,
    age.data_in,
    age.data_out,
    age.status,
    CASE
        WHEN age.data_out <= NOW() THEN 'PASSADO'
        WHEN age.data_in <= NOW() THEN 'EM_ANDAMENTO'
        ELSE 'FUTURO'
    END AS situacao
FROM agendamento AS age
INNER JOIN sala ON sala.id_sala = age.id_sala
INNER JOIN perfil ON perfil.id_user = age.id_user;
