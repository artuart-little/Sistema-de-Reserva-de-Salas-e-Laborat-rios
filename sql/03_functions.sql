-- =============================================================================
-- 03_functions.sql — Funções de Negócio (SECURITY DEFINER + Retorno Escalar)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
-- Todas as funções utilizam SECURITY DEFINER com SET search_path = public
-- para que a role restrita app_reservas opere sem acesso direto às tabelas base.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. criar_reserva(...) -> retorna o ID (INT) da reserva criada
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION criar_reserva(
    p_sala_id INT,
    p_usuario_id INT,
    p_inicio TIMESTAMPTZ,
    p_fim TIMESTAMPTZ,
    p_qtd_participantes INT,
    p_finalidade VARCHAR
)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_reserva_id INT;
BEGIN
    IF p_sala_id IS NULL OR p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Sala e usuário são obrigatórios para criar uma reserva.';
    END IF;

    IF p_inicio IS NULL OR p_fim IS NULL OR p_fim <= p_inicio THEN
        RAISE EXCEPTION 'Período inválido: o horário de término deve ser posterior ao início.';
    END IF;

    -- Validação pelo horário exato (NOW()), impedindo reservas em hora já passada.
    IF p_inicio < NOW() THEN
        RAISE EXCEPTION 'Não é permitido criar uma reserva em horário já passado.';
    END IF;

    IF p_qtd_participantes IS NULL OR p_qtd_participantes <= 0 THEN
        RAISE EXCEPTION 'A quantidade de participantes deve ser maior que zero.';
    END IF;

    IF p_finalidade IS NULL OR length(trim(p_finalidade)) = 0 THEN
        RAISE EXCEPTION 'A finalidade da reserva é obrigatória.';
    END IF;

    INSERT INTO reserva (
        sala_id,
        usuario_id,
        periodo,
        qtd_participantes,
        finalidade,
        status
    )
    VALUES (
        p_sala_id,
        p_usuario_id,
        tstzrange(p_inicio, p_fim, '[)'),
        p_qtd_participantes,
        trim(p_finalidade),
        'ATIVA'
    )
    RETURNING id INTO v_reserva_id;

    RETURN v_reserva_id;

EXCEPTION
    -- Preserva o SQLSTATE 23P01 da constraint sem_conflito para HTTP 409 Conflict.
    WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Conflito de horário: a sala já possui uma reserva ativa nesse período.'
            USING ERRCODE = '23P01';
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. cancelar_reserva(...) -> retorna o ID (INT) da reserva cancelada
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cancelar_reserva(
    p_reserva_id INT,
    p_usuario_id INT,
    p_motivo VARCHAR
)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_dono_id INT;
    v_status_atual status_reserva;
    v_inicio_reserva TIMESTAMPTZ;
    v_perfil_solicitante perfil_usuario;
BEGIN
    IF p_reserva_id IS NULL OR p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'O identificador da reserva e o usuário solicitante são obrigatórios.';
    END IF;

    IF p_motivo IS NULL OR length(trim(p_motivo)) = 0 THEN
        RAISE EXCEPTION 'O motivo do cancelamento é obrigatório.';
    END IF;

    SELECT r.usuario_id, r.status, lower(r.periodo)
    INTO v_dono_id, v_status_atual, v_inicio_reserva
    FROM reserva r
    WHERE r.id = p_reserva_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reserva #% não encontrada.', p_reserva_id;
    END IF;

    SELECT u.perfil
    INTO v_perfil_solicitante
    FROM usuario u
    WHERE u.id = p_usuario_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Usuário solicitante #% não encontrado.', p_usuario_id;
    END IF;

    IF v_status_atual = 'CANCELADA' THEN
        RAISE EXCEPTION 'A reserva #% já está cancelada.', p_reserva_id;
    END IF;

    IF v_status_atual = 'CONCLUIDA' THEN
        RAISE EXCEPTION 'Não é permitido cancelar uma reserva já concluída.';
    END IF;

    -- Validação pelo horário exato: não cancela reserva que já começou ou passou.
    IF v_inicio_reserva <= NOW() THEN
        RAISE EXCEPTION 'Não é permitido cancelar uma reserva cujo horário já iniciou ou passou.';
    END IF;

    IF p_usuario_id <> v_dono_id AND v_perfil_solicitante <> 'COORDENADOR' THEN
        RAISE EXCEPTION 'Permissão negada: apenas o titular da reserva ou um coordenador pode cancelá-la.';
    END IF;

    UPDATE reserva
    SET
        status = 'CANCELADA',
        motivo_cancelamento = trim(p_motivo)
    WHERE id = p_reserva_id;

    RETURN p_reserva_id;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. taxa_ocupacao(p_sala_id, p_mes) -> retorna percentual NUMERIC(5,2)
-- -----------------------------------------------------------------------------
-- Fórmula simples: (horas reservadas no mês / (dias do mês * 14 horas diárias)) * 100.
CREATE OR REPLACE FUNCTION taxa_ocupacao(
    p_sala_id INT,
    p_mes DATE
)
RETURNS NUMERIC(5,2)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_primeiro_dia DATE;
    v_proximo_mes DATE;
    v_dias_mes INT;
    v_horas_disponiveis NUMERIC;
    v_horas_ocupadas NUMERIC;
BEGIN
    IF p_sala_id IS NULL OR p_mes IS NULL THEN
        RAISE EXCEPTION 'A sala e o mês de referência são obrigatórios.';
    END IF;

    PERFORM 1 FROM sala s WHERE s.id = p_sala_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sala #% não encontrada.', p_sala_id;
    END IF;

    v_primeiro_dia := date_trunc('month', p_mes)::DATE;
    v_proximo_mes := (v_primeiro_dia + INTERVAL '1 month')::DATE;
    v_dias_mes := (v_proximo_mes - v_primeiro_dia);
    v_horas_disponiveis := v_dias_mes * 14.0;

    SELECT COALESCE(
        SUM(EXTRACT(EPOCH FROM (upper(r.periodo) - lower(r.periodo))) / 3600.0),
        0
    )
    INTO v_horas_ocupadas
    FROM reserva r
    WHERE r.sala_id = p_sala_id
      AND r.status IN ('ATIVA', 'CONCLUIDA')
      AND lower(r.periodo) >= (v_primeiro_dia::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo')
      AND lower(r.periodo) <  (v_proximo_mes::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo');

    RETURN ROUND((v_horas_ocupadas / v_horas_disponiveis) * 100.0, 2);
END;
$$;
