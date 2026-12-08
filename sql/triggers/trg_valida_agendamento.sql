CREATE OR REPLACE FUNCTION fn_valida_agendamento()
RETURNS TRIGGER AS
$$
BEGIN
    PERFORM check_agendamento(NEW.id_sala, NEW.id_user, NEW.data_in, NEW.data_out); 
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_valida_agendamento
    BEFORE INSERT ON agendamento FOR EACH ROW EXECUTE FUNCTION fn_valida_agendamento();
