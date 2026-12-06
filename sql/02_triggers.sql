-- =============================================================================
-- 02_triggers.sql — 2 Triggers Obrigatórios (Regra de Negócio e Auditoria)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
--   1. trg_validar_reserva (BEFORE INSERT OR UPDATE):
--      Valida capacidade da sala e duração por reserva (30 minutos a 4 horas),
--      além de atualizar automaticamente atualizado_em em UPDATE.
--   2. trg_auditoria_reserva (AFTER INSERT OR UPDATE):
--      Registra em log_reserva toda inserção, atualização e cancelamento com
--      SESSION_USER (preservando app_reservas sob SECURITY DEFINER).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Trigger de Regra de Negócio: fn_validar_regra_reserva()
-- -----------------------------------------------------------------------------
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

        -- Ao cancelar ou concluir uma reserva, não repete as validações de criação.
        IF NEW.status IN ('CANCELADA', 'CONCLUIDA') THEN
            RETURN NEW;
        END IF;
    END IF;

    -- 1) Valida existência e capacidade máxima da sala.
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

    -- 2) Valida duração mínima (30 minutos) e máxima (4 horas) por reserva.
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

-- -----------------------------------------------------------------------------
-- 2. Trigger de Auditoria: fn_auditar_reserva()
-- -----------------------------------------------------------------------------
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
            dados_anteriores,
            dados_novos,
            executado_por
        )
        VALUES (
            NEW.id,
            'INSERCAO',
            NULL,
            NEW.status,
            NULL,
            to_jsonb(NEW),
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
            dados_anteriores,
            dados_novos,
            executado_por
        )
        VALUES (
            NEW.id,
            v_operacao,
            OLD.status,
            NEW.status,
            to_jsonb(OLD),
            to_jsonb(NEW),
            SESSION_USER
        );
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_auditoria_reserva
    AFTER INSERT OR UPDATE ON reserva
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditar_reserva();
