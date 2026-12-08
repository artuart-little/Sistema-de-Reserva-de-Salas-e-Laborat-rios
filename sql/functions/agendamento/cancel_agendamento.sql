CREATE OR REPLACE FUNCTION cancel_agendamento( _id_agendamento INT, _id_user INT )
RETURNS JSON AS
$$
DECLARE
    age agendamento%ROWTYPE;
BEGIN
    SELECT * INTO age FROM agendamento WHERE id_agendamento = _id_agendamento;

    IF NOT tem_permissao(_id_user) THEN
        RAISE EXCEPTION 'Apenas ADMIN/MODERADOR pode cancelar.';
    END IF;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Agendamento % não encontrado.', _id_agendamento;
    END IF;

    IF age.status = 'CANCELADO' THEN
        RAISE EXCEPTION 'Agendamento % já está cancelado.', _id_agendamento;
    END IF;

    IF age.data_in <= NOW() THEN
        RAISE EXCEPTION 'Não é possível cancelar um agendamento que já começou ou já passou.';
    END IF;

    IF age.id_user <> _id_user THEN
        RAISE EXCEPTION 'Apenas o dono do agendamento pode cancelar.';
    END IF;

    UPDATE agendamento SET
        status = 'CANCELADO',
        update_at = NOW()
        WHERE id_agendamento = _id_agendamento;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id_agendamento', _id_agendamento, 'status', 'CANCELADO')
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
