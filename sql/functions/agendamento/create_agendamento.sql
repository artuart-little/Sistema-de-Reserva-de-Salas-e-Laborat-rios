-- # CRIAÇÃO DE AGENDAMENTO (o "criar_reserva" do enunciado)
CREATE OR REPLACE FUNCTION create_agendamento( _id_sala INT, _id_user INT, _data_in TIMESTAMPTZ, _periodo INT )
RETURNS JSON AS
$$
DECLARE
    new_id INT;
BEGIN
    IF _periodo NOT IN (1, 2) THEN
        RAISE EXCEPTION 'Período deve ser 1 ou 2 (blocos de 2 horas).';
    END IF;

    INSERT INTO agendamento (id_sala, id_user, data_in, data_out)
        VALUES (_id_sala, _id_user, _data_in, _data_in + _periodo * INTERVAL '2 hours')
        RETURNING id_agendamento INTO new_id;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', ( SELECT row_to_json(v) FROM v_agenda_dia AS v WHERE v.id_agendamento = new_id )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
