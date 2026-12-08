-- ## CRIAÇÃO DE SALA
CREATE OR REPLACE FUNCTION create_sala( _id_autor INT, _id_recursos INT, _tipo_sala role_sala, _capacidade INT )
RETURNS JSON AS
$$
DECLARE
    new_sala sala%ROWTYPE;
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    INSERT INTO sala (tipo_sala, capacidade, id_recursos)
        VALUES (_tipo_sala, _capacidade, _id_recursos)
        RETURNING * INTO new_sala;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', row_to_json(new_sala)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
