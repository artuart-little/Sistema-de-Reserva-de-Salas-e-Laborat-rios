CREATE OR REPLACE FUNCTION taxa_ocupacao( _id_sala INT, _mes DATE )
RETURNS NUMERIC AS
$$
DECLARE
    horas_agendadas NUMERIC;
    dias_no_mes INT;
BEGIN

    IF NOT EXISTS ( SELECT id_sala FROM sala WHERE id_sala = _id_sala ) THEN
        RAISE EXCEPTION 'Sala % não encontrada.', _id_sala;
    END IF;

    -- EXTRACT(EPOCH ...) = duração em segundos; / 3600 = em horas
    SELECT COALESCE( SUM( EXTRACT(EPOCH FROM data_out - data_in) / 3600 ), 0 )
        INTO horas_agendadas
        FROM agendamento
        WHERE id_sala = _id_sala
          AND status = 'ATIVO'
          AND date_trunc('month', data_in) = date_trunc('month', _mes);

    dias_no_mes := (date_trunc('month', _mes) + INTERVAL '1 month')::DATE - date_trunc('month', _mes)::DATE;
    
    RETURN ROUND( horas_agendadas / (dias_no_mes * 8) * 100, 2 );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
