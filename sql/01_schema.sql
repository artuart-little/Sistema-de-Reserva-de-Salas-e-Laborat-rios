SET client_encoding = 'UTF8';

ALTER DATABASE sistema_reservas SET timezone TO 'America/Sao_Paulo';
SET TIME ZONE 'America/Sao_Paulo';

-- 1. Extensão
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- 2. Tipos
CREATE TYPE tipo_sala AS ENUM (
    'SALA_AULA',
    'LABORATORIO',
    'AUDITORIO',
    'SALA_REUNIAO'
);

CREATE TYPE perfil_usuario AS ENUM (
    'PROFESSOR',
    'TECNICO',
    'COORDENADOR',
    'ALUNO'
);

CREATE TYPE status_reserva AS ENUM (
    'ATIVA',
    'CANCELADA',
    'CONCLUIDA'
);

CREATE DOMAIN email_valido AS VARCHAR(180)
    CONSTRAINT ck_formato_email CHECK (VALUE ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');

-- 3. Tabelas
CREATE TABLE usuario (
    id SERIAL CONSTRAINT pk_usuario PRIMARY KEY,
    nome VARCHAR(120) NOT NULL,
    email email_valido NOT NULL CONSTRAINT uq_usuario_email UNIQUE,
    matricula VARCHAR(30) NOT NULL CONSTRAINT uq_usuario_matricula UNIQUE,
    perfil perfil_usuario NOT NULL,
    criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE sala (
    id SERIAL CONSTRAINT pk_sala PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL CONSTRAINT uq_sala_codigo UNIQUE,
    nome VARCHAR(100) NOT NULL,
    bloco VARCHAR(30) NOT NULL,
    tipo tipo_sala NOT NULL,
    capacidade INT NOT NULL CONSTRAINT ck_sala_capacidade_positiva CHECK (capacidade > 0)
);

CREATE TABLE recurso (
    id SERIAL CONSTRAINT pk_recurso PRIMARY KEY,
    nome VARCHAR(80) NOT NULL CONSTRAINT uq_recurso_nome UNIQUE,
    descricao VARCHAR(200) NOT NULL
);

CREATE TABLE sala_recurso (
    sala_id INT NOT NULL,
    recurso_id INT NOT NULL,
    quantidade INT NOT NULL DEFAULT 1
        CONSTRAINT ck_sala_recurso_qtd_positiva CHECK (quantidade > 0),

    CONSTRAINT pk_sala_recurso PRIMARY KEY (sala_id, recurso_id),
    CONSTRAINT fk_sala_recurso_sala FOREIGN KEY (sala_id)
        REFERENCES sala (id)
        ON DELETE CASCADE,
    CONSTRAINT fk_sala_recurso_recurso FOREIGN KEY (recurso_id)
        REFERENCES recurso (id)
        ON DELETE RESTRICT
);

CREATE TABLE reserva (
    id SERIAL CONSTRAINT pk_reserva PRIMARY KEY,
    sala_id INT NOT NULL,
    usuario_id INT NOT NULL,
    periodo TSTZRANGE NOT NULL,
    qtd_participantes INT NOT NULL
        CONSTRAINT ck_reserva_participantes_positivos CHECK (qtd_participantes > 0),
    finalidade VARCHAR(200) NOT NULL,
    status status_reserva NOT NULL DEFAULT 'ATIVA',
    motivo_cancelamento VARCHAR(200),
    criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    atualizado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_reserva_sala FOREIGN KEY (sala_id)
        REFERENCES sala (id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_reserva_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (id)
        ON DELETE RESTRICT,
    CONSTRAINT ck_reserva_periodo_valido CHECK (
        NOT isempty(periodo)
        AND lower(periodo) IS NOT NULL
        AND upper(periodo) IS NOT NULL
    ),
    CONSTRAINT ck_reserva_motivo_cancelamento CHECK (
        status <> 'CANCELADA'
        OR (motivo_cancelamento IS NOT NULL AND length(trim(motivo_cancelamento)) > 0)
    )
);

-- impede sobreposição de horários ativos na mesma sala
ALTER TABLE reserva ADD CONSTRAINT sem_conflito
    EXCLUDE USING gist (sala_id WITH =, periodo WITH &&)
    WHERE (status = 'ATIVA');

CREATE TABLE log_reserva (
    id SERIAL CONSTRAINT pk_log_reserva PRIMARY KEY,
    reserva_id INT,
    operacao VARCHAR(20) NOT NULL
        CONSTRAINT ck_log_operacao_valida CHECK (
            operacao IN ('INSERCAO', 'ATUALIZACAO', 'CANCELAMENTO')
        ),
    status_anterior status_reserva,
    status_novo status_reserva NOT NULL,
    executado_por VARCHAR(63) NOT NULL DEFAULT SESSION_USER,
    ocorrido_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_log_reserva FOREIGN KEY (reserva_id)
        REFERENCES reserva (id)
        ON DELETE SET NULL
);
