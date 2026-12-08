CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
    SELECT
        sala.id_sala,
        sala.tipo_sala,
        date_trunc('month', age.data_in)::DATE AS mes,
        COUNT(*) AS total_agendamentos,
        SUM(age.data_out - age.data_in) AS horas_ocupadas,
        taxa_ocupacao(sala.id_sala, date_trunc('month', age.data_in)::DATE) AS taxa_ocupacao
    FROM agendamento AS age
    INNER JOIN sala ON sala.id_sala = age.id_sala
    WHERE age.status = 'ATIVO'
    GROUP BY sala.id_sala, sala.tipo_sala, date_trunc('month', age.data_in)::DATE;


CREATE OR REPLACE FUNCTION refresh_ocupacao_mensal()
RETURNS VOID AS
$$
BEGIN
    REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
