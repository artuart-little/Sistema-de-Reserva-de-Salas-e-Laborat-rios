-- =============================================================================
-- 03_functions.sql — Funções de Negócio (SECURITY DEFINER + search_path)
-- Sistema de Reserva de Salas e Laboratórios (PostgreSQL 16)
-- =============================================================================
-- Todas as funções utilizam SECURITY DEFINER com SET search_path = public, pg_temp
-- para que a role restrita app_reservas opere sem acesso direto às tabelas base.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. criar_reserva(...)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION criar_reserva(
    p_sala_id INT,
    p_usuario_id INT,
    p_inicio TIMESTAMPTZ,
    p_fim TIMESTAMPTZ,
    p_qtd_participantes INT,
    p_finalidade VARCHAR
)
RETURNS TABLE (
    reserva_id INT,
    sala_id INT,
    sala_codigo VARCHAR,
    sala_nome VARCHAR,
    usuario_id INT,
    usuario_nome VARCHAR,
    inicio TIMESTAMPTZ,
    fim TIMESTAMPTZ,
    qtd_participantes INT,
    finalidade VARCHAR,
    status status_reserva
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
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

    RETURN QUERY
    SELECT
        r.id,
        s.id,
        s.codigo,
        s.nome,
        u.id,
        u.nome,
        lower(r.periodo),
        upper(r.periodo),
        r.qtd_participantes,
        r.finalidade,
        r.status
    FROM reserva r
    INNER JOIN sala s ON s.id = r.sala_id
    INNER JOIN usuario u ON u.id = r.usuario_id
    WHERE r.id = v_reserva_id;

EXCEPTION
    -- Preserva o SQLSTATE 23P01 da constraint sem_conflito para HTTP 409 Conflict.
    WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Conflito de horário: a sala já possui uma reserva ativa nesse período.'
            USING ERRCODE = '23P01';
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. cancelar_reserva(...)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cancelar_reserva(
    p_reserva_id INT,
    p_usuario_id INT,
    p_motivo VARCHAR
)
RETURNS TABLE (
    reserva_id INT,
    sala_codigo VARCHAR,
    status status_reserva,
    motivo_cancelamento VARCHAR,
    atualizado_em TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_dono_id INT;
    v_status_atual status_reserva;
    v_inicio_reserva TIMESTAMPTZ;
    v_sala_codigo VARCHAR(20);
    v_perfil_solicitante perfil_usuario;
    v_atualizado_em TIMESTAMPTZ;
BEGIN
    IF p_reserva_id IS NULL OR p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'O identificador da reserva e o usuário solicitante são obrigatórios.';
    END IF;

    IF p_motivo IS NULL OR length(trim(p_motivo)) = 0 THEN
        RAISE EXCEPTION 'O motivo do cancelamento é obrigatório.';
    END IF;

    SELECT r.usuario_id, r.status, lower(r.periodo), s.codigo
    INTO v_dono_id, v_status_atual, v_inicio_reserva, v_sala_codigo
    FROM reserva r
    INNER JOIN sala s ON s.id = r.sala_id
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
    WHERE reserva.id = p_reserva_id
    RETURNING reserva.atualizado_em INTO v_atualizado_em;

    RETURN QUERY
    SELECT
        p_reserva_id,
        v_sala_codigo,
        'CANCELADA'::status_reserva,
        trim(p_motivo)::VARCHAR,
        v_atualizado_em;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. taxa_ocupacao(p_sala_id, p_mes)
-- -----------------------------------------------------------------------------
-- Fórmula simples: (horas reservadas no mês / (dias do mês * 14 horas diárias)) * 100.
CREATE OR REPLACE FUNCTION taxa_ocupacao(
    p_sala_id INT,
    p_mes DATE
)
RETURNS NUMERIC(5,2)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_primeiro_dia DATE;
    v_dias_mes INT;
    v_periodo_mes TSTZRANGE;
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
    v_dias_mes := EXTRACT(DAY FROM (v_primeiro_dia + INTERVAL '1 month - 1 day'))::INT;
    v_horas_disponiveis := v_dias_mes * 14.0;

    v_periodo_mes := tstzrange(
        v_primeiro_dia::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo',
        (v_primeiro_dia + INTERVAL '1 month')::TIMESTAMP AT TIME ZONE 'America/Sao_Paulo',
        '[)'
    );

    SELECT COALESCE(
        SUM(
            EXTRACT(EPOCH FROM (
                upper(r.periodo * v_periodo_mes) - lower(r.periodo * v_periodo_mes)
            )) / 3600.0
        ),
        0
    )
    INTO v_horas_ocupadas
    FROM reserva r
    WHERE r.sala_id = p_sala_id
      AND r.status IN ('ATIVA', 'CONCLUIDA')
      AND r.periodo && v_periodo_mes;

    RETURN ROUND((v_horas_ocupadas / v_horas_disponiveis) * 100.0, 2)::NUMERIC(5,2);
END;
$$;
