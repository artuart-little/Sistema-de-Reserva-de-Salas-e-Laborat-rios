-- # UPDATE DE USUÁRIO
-- Parâmetro NULL = mantém o valor atual (COALESCE pega o primeiro valor que não é NULL).
CREATE OR REPLACE FUNCTION update_user( _id_autor INT, _id_user INT, _first_name VARCHAR,
                                        _surname VARCHAR, _email VARCHAR, _id_cargo INT )
RETURNS JSON AS
$$
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    IF NOT EXISTS ( SELECT 1 FROM usuario WHERE id_user = _id_user ) THEN
        RAISE EXCEPTION 'Usuário não encontrado';
    END IF;

    IF EXISTS ( SELECT 1 FROM perfil WHERE email = _email AND id_user <> _id_user ) THEN
        RAISE EXCEPTION 'Email já cadastrado';
    END IF;

    UPDATE perfil SET
        first_name = COALESCE(_first_name, first_name),
        surname = COALESCE(_surname, surname),
        email = COALESCE(_email, email),
        update_at = NOW()
        WHERE id_user = _id_user;

    UPDATE usuario SET
        id_cargo = COALESCE(_id_cargo, id_cargo),
        update_at = NOW()
        WHERE id_user = _id_user;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id', _id_user)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
