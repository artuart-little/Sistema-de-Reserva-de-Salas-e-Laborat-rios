-- 1. Trigger de validação (capacidade e duração)
CREATE OR REPLACE FUNCTION fn_validar_regra_reserva()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacidade_sala INT;
    v_duracao INTERVAL;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        NEW.atualizado_em := NOW();

        IF NEW.status IN ('CANCELADA', 'CONCLUIDA') THEN
            RETURN NEW;
        END IF;
    END IF;

    SELECT s.capacidade
    INTO v_capacidade_sala
    FROM sala s
    WHERE s.id = NEW.sala_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sala #% não encontrada.', NEW.sala_id;
    END IF;

    IF NEW.qtd_participantes > v_capacidade_sala THEN
        RAISE EXCEPTION 'A quantidade de participantes (%) excede a capacidade da sala (% lugares).',
            NEW.qtd_participantes, v_capacidade_sala;
    END IF;

    v_duracao := upper(NEW.periodo) - lower(NEW.periodo);

    IF v_duracao < INTERVAL '30 minutes' OR v_duracao > INTERVAL '4 hours' THEN
        RAISE EXCEPTION 'A duração da reserva deve ser de no mínimo 30 minutos e no máximo 4 horas.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_reserva
    BEFORE INSERT OR UPDATE ON reserva
    FOR EACH ROW
    EXECUTE FUNCTION fn_validar_regra_reserva();

-- 2. Trigger de auditoria
CREATE OR REPLACE FUNCTION fn_auditar_reserva()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_operacao VARCHAR(20);
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO log_reserva (
            reserva_id,
            operacao,
            status_anterior,
            status_novo,
            executado_por
        )
        VALUES (
            NEW.id,
            'INSERCAO',
            NULL,
            NEW.status,
            SESSION_USER
        );
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.status <> 'CANCELADA' AND NEW.status = 'CANCELADA' THEN
            v_operacao := 'CANCELAMENTO';
        ELSE
            v_operacao := 'ATUALIZACAO';
        END IF;

        INSERT INTO log_reserva (
            reserva_id,
            operacao,
            status_anterior,
            status_novo,
            executado_por
        )
        VALUES (
            NEW.id,
            v_operacao,
            OLD.status,
            NEW.status,
            SESSION_USER
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_auditoria_reserva
    AFTER INSERT OR UPDATE ON reserva
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditar_reserva();
