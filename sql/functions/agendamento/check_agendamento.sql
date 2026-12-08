CREATE OR REPLACE FUNCTION check_agendamento( _id_sala INT, _id_user INT,
                                              _data_in TIMESTAMPTZ, _data_out TIMESTAMPTZ )
RETURNS VOID AS
$$
DECLARE
    total_futuros INT;
BEGIN
    -- 1. Sala e usuário existem
    IF NOT EXISTS ( SELECT id_sala FROM sala WHERE id_sala = _id_sala ) THEN
        RAISE EXCEPTION 'Sala % não encontrada.', _id_sala;
    END IF;

    IF NOT EXISTS ( SELECT 1 FROM usuario WHERE id_user = _id_user ) THEN
        RAISE EXCEPTION 'Usuário % não encontrado.', _id_user;
    END IF;

    -- 2. Não agenda no passado
    IF _data_in < NOW() THEN
        RAISE EXCEPTION 'Não é mais possível marcar esse horário.';
    END IF;

    -- 3. Duração máxima: 4 horas
    IF _data_out - _data_in > INTERVAL '4 hours' THEN
        RAISE EXCEPTION 'O agendamento pode durar no máximo 4 horas.';
    END IF;

    -- 4. Horário de funcionamento: (08:00-12:10) ou (14:00-18:10)
    IF NOT (
        (_data_in::TIME >= '08:00' AND _data_out::TIME <= '12:10') OR
        (_data_in::TIME >= '14:00' AND _data_out::TIME <= '18:10')
    ) THEN
        RAISE EXCEPTION 'Horário fora dos turnos (08:00-12:10 e 14:00-18:10).';
    END IF;

    -- 5. Máximo de 3 agendamentos ativos no futuro por usuário
    SELECT COUNT(*) INTO total_futuros
        FROM agendamento
        WHERE id_user = _id_user
          AND status = 'ATIVO'
          AND data_in > NOW();

    IF total_futuros >= 3 THEN
        RAISE EXCEPTION 'Usuário já atingiu o limite de 3 agendamentos futuros.';
    END IF;

    -- 6. Conflito de horário na mesma sala
    IF EXISTS (
        SELECT 1 FROM agendamento
        WHERE id_sala = _id_sala
          AND status = 'ATIVO'
          AND data_in < _data_out
          AND data_out > _data_in
    ) THEN
        RAISE EXCEPTION 'Já existe agendamento nessa sala nesse horário.';
    END IF;
END;
$$ LANGUAGE plpgsql;
