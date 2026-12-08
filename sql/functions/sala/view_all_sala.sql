-- ## LISTA DE SALAS
-- RETURN -> { success, detail, data: [ {id_sala, tipo_sala, capacidade, id_recursos, ...}, ... ] }
CREATE OR REPLACE FUNCTION view_all_sala()
RETURNS JSON AS
$$
BEGIN
    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', ( SELECT json_agg(sala) FROM sala )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
