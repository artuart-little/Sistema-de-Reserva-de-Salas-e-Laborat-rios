CREATE OR REPLACE FUNCTION view_agendamento_usuario( _id_user INT )
RETURNS JSON AS
$$
BEGIN
    IF NOT EXISTS ( SELECT 1 FROM usuario WHERE id_user = _id_user ) THEN
        RAISE EXCEPTION 'Usuário não encontrado';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object(
            'user_name',   ( SELECT first_name FROM perfil WHERE id_user = _id_user ),
            'age_current', ( SELECT json_agg(v) FROM v_reservas_usuario AS v
                             WHERE v.id_user = _id_user AND v.data_in::DATE = CURRENT_DATE ),
            'age_future',  ( SELECT json_agg(v) FROM v_reservas_usuario AS v
                             WHERE v.id_user = _id_user AND v.data_in::DATE > CURRENT_DATE ),
            'age_history', ( SELECT json_agg(v) FROM v_reservas_usuario AS v
                             WHERE v.id_user = _id_user AND v.data_in::DATE < CURRENT_DATE )
        )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


CREATE OR REPLACE FUNCTION view_all_agendamento()
RETURNS JSON AS
$$
BEGIN
    RETURN json_build_object(
        'success', true,
        'detail', '',
'data', json_build_object(
            'age_current', ( SELECT json_agg(v) FROM v_agenda_dia AS v
                             WHERE v.dia = CURRENT_DATE ),
            'age_future',  ( SELECT json_agg(v) FROM v_agenda_dia AS v
                             WHERE v.dia > CURRENT_DATE ),
            'age_history', ( SELECT json_agg(v) FROM v_agenda_dia AS v
                             WHERE v.dia BETWEEN CURRENT_DATE - 30 AND CURRENT_DATE - 1 )
        )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
