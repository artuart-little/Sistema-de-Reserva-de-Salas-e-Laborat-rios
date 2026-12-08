-- ## UPDATE SALA
-- Parâmetro NULL = mantém o valor atual.
CREATE OR REPLACE FUNCTION update_sala( _id_autor INT, _id_sala INT, _id_recursos INT, _tipo_sala role_sala,
                                        _capacidade INT )
RETURNS JSON AS
$$
DECLARE
    current_sala sala%ROWTYPE;
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    UPDATE sala SET
        tipo_sala = COALESCE(_tipo_sala, tipo_sala),
        capacidade = COALESCE(_capacidade, capacidade),
        id_recursos = COALESCE(_id_recursos, id_recursos),
        update_at = NOW()
        WHERE id_sala = _id_sala
        RETURNING * INTO current_sala;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sala não encontrada';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', row_to_json(current_sala)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
