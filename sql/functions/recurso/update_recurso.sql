-- ## UPDATE DE RECURSOS
-- Parâmetro NULL = mantém o valor atual.
CREATE OR REPLACE FUNCTION update_recurso( _id_autor INT, _id INT, _quadro INT, _projetor INT,
                                           _computador INT, _mesa INT, _cadeira INT, _carteira INT,
                                           _ar_cond INT, _ventilador INT, _televisao INT, _lousa INT )
RETURNS JSON AS
$$
DECLARE
    current_recurso recurso_sala%ROWTYPE;
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    UPDATE recurso_sala SET
        quadro = COALESCE(_quadro, quadro),
        projetor = COALESCE(_projetor, projetor),
        computador = COALESCE(_computador, computador),
        mesa = COALESCE(_mesa, mesa),
        cadeira = COALESCE(_cadeira, cadeira),
        carteira = COALESCE(_carteira, carteira),
        ar_condicionado = COALESCE(_ar_cond, ar_condicionado),
        ventilador = COALESCE(_ventilador, ventilador),
        televisao = COALESCE(_televisao, televisao),
        lousa = COALESCE(_lousa, lousa),
        update_at = NOW()
        WHERE id = _id
        RETURNING * INTO current_recurso;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Recurso não encontrado';
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', row_to_json(current_recurso)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
