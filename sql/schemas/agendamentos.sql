-- Extensão necessária para a constraint sem_conflito (permite usar "=" em um índice GiST)
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ENUNS
CREATE TYPE status_agendamento AS ENUM ('ATIVO', 'CANCELADO');

-- TABELAS
CREATE TABLE agendamento (
    id_agendamento INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_sala INT NOT NULL,
    id_user INT NOT NULL,
    data_in TIMESTAMPTZ NOT NULL,
    data_out TIMESTAMPTZ NOT NULL,
    status status_agendamento NOT NULL DEFAULT 'ATIVO',

    create_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    update_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT ck_data_out_maior CHECK (data_out > data_in),

    CONSTRAINT fk_id_sala FOREIGN KEY (id_sala) REFERENCES sala(id_sala)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_id_user FOREIGN KEY (id_user) REFERENCES usuario(id_user)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT sem_conflito EXCLUDE USING gist (
        id_sala WITH =,
        tstzrange(data_in, data_out) WITH &&
    ) WHERE (status = 'ATIVO')
);

CREATE TABLE log_agendamento (
    id_log INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_agendamento INT,
    operacao VARCHAR(12) NOT NULL CHECK (operacao IN ('INSERCAO', 'ATUALIZACAO', 'CANCELAMENTO')),
    status_anterior status_agendamento,
    status_novo status_agendamento NOT NULL,
    usuario_banco VARCHAR(100) NOT NULL DEFAULT SESSION_USER,
    create_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_id_agendamento FOREIGN KEY (id_agendamento) REFERENCES agendamento(id_agendamento)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);
