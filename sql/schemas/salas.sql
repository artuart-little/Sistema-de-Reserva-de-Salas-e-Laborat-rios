-- ENUNS
CREATE TYPE role_sala AS ENUM ('AUDITORIO', 'LABORATORIO', 'SALA');

-- TABELAS
CREATE TABLE recurso_sala (
    id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    quadro INT NOT NULL DEFAULT 0 CHECK (quadro >= 0),
    projetor INT NOT NULL DEFAULT 0 CHECK (projetor >= 0),
    computador INT NOT NULL DEFAULT 0 CHECK (computador >= 0),
    mesa INT NOT NULL DEFAULT 0 CHECK (mesa >= 0),
    cadeira INT NOT NULL DEFAULT 0 CHECK (cadeira >= 0),
    carteira INT NOT NULL DEFAULT 0 CHECK (carteira >= 0),
    ar_condicionado INT NOT NULL DEFAULT 0 CHECK (ar_condicionado >= 0),
    ventilador INT NOT NULL DEFAULT 0 CHECK (ventilador >= 0),
    televisao INT NOT NULL DEFAULT 0 CHECK (televisao >= 0),
    lousa INT NOT NULL DEFAULT 0 CHECK (lousa >= 0),

    create_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    update_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE sala (
    id_sala INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tipo_sala role_sala NOT NULL DEFAULT 'SALA',
    capacidade INT NOT NULL DEFAULT 20 CHECK (capacidade > 0),
    id_recursos INT,

    create_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    update_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_id_recursos FOREIGN KEY (id_recursos) REFERENCES recurso_sala(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);
