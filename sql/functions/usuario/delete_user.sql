-- # DELETE DE USUÁRIO
-- O perfil é apagado junto (ON DELETE CASCADE).
-- Usuário com agendamentos não pode ser apagado (ON DELETE RESTRICT), para não perder histórico.
CREATE OR REPLACE FUNCTION delete_user( _id_autor INT, _id_user INT )
RETURNS JSON AS
$$
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    IF EXISTS ( SELECT 1 FROM agendamento WHERE id_user = _id_user ) THEN
        RAISE EXCEPTION 'Usuário possui agendamentos e não pode ser removido';
    END IF;

    DELETE FROM usuario WHERE id_user = _id_user;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Usuário não encontrado';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id', _id_user)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
