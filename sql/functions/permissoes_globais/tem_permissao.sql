-- # PERMISSÃO DE GESTÃO
-- Retorna TRUE se o usuário for ADMIN ou MODERADOR.
-- Usada por todas as funções de criar/editar/apagar usuário, sala e recurso.
CREATE OR REPLACE FUNCTION tem_permissao(_id_user INT)
RETURNS BOOLEAN AS
$$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM usuario
        INNER JOIN cargo ON cargo.id_cargo = usuario.id_cargo
        WHERE usuario.id_user = _id_user
          AND cargo.name IN ('ADMIN', 'MODERADOR')
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
