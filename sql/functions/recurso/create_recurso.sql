-- ## CRIAÇÃO DE RECURSOS (conjunto de itens que pode ser ligado a uma ou mais salas)
-- Quantidade negativa é barrada pelos CHECK da tabela recurso_sala.
CREATE OR REPLACE FUNCTION create_recurso( _id_autor INT, _quadro INT, _projetor INT, _computador INT,
                                           _mesa INT, _cadeira INT, _carteira INT, _ar_cond INT,
                                           _ventilador INT, _televisao INT, _lousa INT )
RETURNS JSON AS
$$
DECLARE
    new_recursos recurso_sala%ROWTYPE;
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    INSERT INTO recurso_sala ( quadro, projetor, computador, mesa, cadeira, carteira,
                               ar_condicionado, ventilador, televisao, lousa )
        VALUES ( _quadro, _projetor, _computador, _mesa, _cadeira, _carteira,
                 _ar_cond, _ventilador, _televisao, _lousa )
        RETURNING * INTO new_recursos;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', row_to_json(new_recursos)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
