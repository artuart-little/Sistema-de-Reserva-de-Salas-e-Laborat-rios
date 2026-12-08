-- ## VIEW RECURSOS
-- full_detail = TRUE  -> uma linha por (recurso, sala). Um recurso usado por 2 salas
--                        aparece 2 vezes; um recurso sem sala aparece com id_sala = null.
--                        O backend agrupa pelo "id" do recurso.
--   RETURN -> { success, detail, data: [ {id, quadro, ..., id_sala, tipo_sala}, ... ] }
-- full_detail = FALSE -> só os ids
--   RETURN -> { success, detail, data: [1, 2, 3] }
CREATE OR REPLACE FUNCTION view_recursos( full_detail BOOLEAN )
RETURNS JSON AS
$$
BEGIN
    IF full_detail THEN
        RETURN json_build_object(
            'success', true,
            'detail', '',
            'data', ( SELECT json_agg(linha)
                      FROM ( SELECT recurso_sala.*, sala.id_sala, sala.tipo_sala
                             FROM recurso_sala
                             LEFT JOIN sala ON sala.id_recursos = recurso_sala.id ) AS linha )
        );
    END IF;

    RETURN json_build_object(
        'success', true,
        'detail', '',
        'data', ( SELECT json_agg(id) FROM recurso_sala )
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
