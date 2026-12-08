-- ## DELETE SALA
-- Sala com agendamentos não pode ser apagada (ON DELETE RESTRICT), para não perder histórico.
CREATE OR REPLACE FUNCTION delete_sala( _id_autor INT, _id_sala INT )
RETURNS JSON AS
$$
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    IF EXISTS ( SELECT 1 FROM agendamento WHERE id_sala = _id_sala ) THEN
        RAISE EXCEPTION 'Sala possui agendamentos e não pode ser removida';
    END IF;

    DELETE FROM sala WHERE id_sala = _id_sala;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sala não encontrada';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id_sala', _id_sala)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
