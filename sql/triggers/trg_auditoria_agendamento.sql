CREATE OR REPLACE FUNCTION fn_auditoria_agendamento()
RETURNS TRIGGER AS
$$
DECLARE
    _operacao VARCHAR(12);
BEGIN
    IF TG_OP = 'INSERT' THEN
        _operacao := 'INSERCAO';
    ELSIF NEW.status = 'CANCELADO' THEN
        _operacao := 'CANCELAMENTO';
    ELSE
        _operacao := 'ATUALIZACAO';
    END IF;

    INSERT INTO log_agendamento (id_agendamento, operacao, status_anterior, status_novo)
        VALUES (NEW.id_agendamento, _operacao, OLD.status, NEW.status);

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_auditoria_agendamento
    AFTER INSERT OR UPDATE ON agendamento
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditoria_agendamento();
