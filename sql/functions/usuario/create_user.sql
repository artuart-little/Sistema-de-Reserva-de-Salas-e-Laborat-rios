-- # CRIAÇÃO DE USUÁRIO
-- _id_autor = quem está criando (precisa ter permissão)
CREATE OR REPLACE FUNCTION create_user( _id_autor INT, _first_name VARCHAR, _surname VARCHAR,
                                        _hash_senha VARCHAR, _email VARCHAR, _id_cargo INT )
RETURNS JSON AS
$$
DECLARE
    new_id_user INT;
BEGIN
    IF NOT tem_permissao(_id_autor) THEN
        RAISE EXCEPTION 'Usuário não possui permissão';
    END IF;

    IF NOT EXISTS ( SELECT 1 FROM cargo WHERE id_cargo = _id_cargo ) THEN
        RAISE EXCEPTION 'Cargo inválido';
    END IF;

    IF EXISTS ( SELECT 1 FROM perfil WHERE email = _email ) THEN
        RAISE EXCEPTION 'Email já cadastrado';
    END IF;

    -- # Criação do Usuário
    INSERT INTO usuario (id_cargo) VALUES (_id_cargo)
        RETURNING id_user INTO new_id_user;

    -- # Criação do Perfil do Usuário
    INSERT INTO perfil (id_user, first_name, surname, hash_senha, email)
        VALUES (new_id_user, _first_name, _surname, _hash_senha, _email);

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', json_build_object('id', new_id_user, 'nome', _first_name)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
