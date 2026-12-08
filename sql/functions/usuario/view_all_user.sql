-- # LISTA DE USUÁRIOS
-- RETURN -> { success, detail, data: [ {id, nome, cargo}, ... ] }
CREATE OR REPLACE FUNCTION view_all_user()
RETURNS JSON AS
$$
BEGIN
    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', ( SELECT json_agg( json_build_object(
                        'id', usuario.id_user,
                        'nome', perfil.first_name,
                        'cargo', cargo.name ) )
                  FROM usuario
                  INNER JOIN perfil ON perfil.id_user = usuario.id_user
                  INNER JOIN cargo ON cargo.id_cargo = usuario.id_cargo )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
