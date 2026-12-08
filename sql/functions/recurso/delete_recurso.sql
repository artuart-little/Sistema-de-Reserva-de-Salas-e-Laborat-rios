-- ## DELETE DE RECURSOS
-- As salas que usavam esse conjunto ficam com id_recursos = NULL (ON DELETE SET NULL).
CREATE OR REPLACE FUNCTION delete_recurso( _id_autor INT, _id INT )
RETURNS JSON AS
$$
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    DELETE FROM recurso_sala WHERE id = _id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Recurso não encontrado';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id', _id)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
