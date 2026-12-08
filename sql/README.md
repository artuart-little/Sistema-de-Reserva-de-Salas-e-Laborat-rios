# Banco de dados — Sistema de Reserva de Salas e Laboratórios

Toda regra de negócio está no PostgreSQL 16. A aplicação só chama functions e lê views,
conectada como `app_reservas`.

## 1. Estrutura

```text
sql/
├── schemas/
│   ├── usuarios.sql                 # role_user, cargo, usuario, perfil
│   ├── salas.sql                    # role_sala, recurso_sala, sala
│   └── agendamentos.sql             # btree_gist, status_agendamento, agendamento (+ sem_conflito), log_agendamento
├── functions/
│   ├── permissoes_globais/
│   │   └── tem_permissao.sql        # ADMIN/MODERADOR podem gerenciar
│   ├── usuario/                     # create_user, update_user, delete_user, view_all_user
│   ├── recurso/                     # create/update/delete/view de recurso_sala
│   ├── sala/                        # create/update/delete/view de sala
│   └── agendamento/
│       ├── check_agendamento.sql    # TODAS as regras para poder agendar (RAISE EXCEPTION)
│       ├── create_agendamento.sql   # = criar_reserva do enunciado
│       ├── cancel_agendamento.sql
│       ├── view_agendamento.sql     # view_agendamento_usuario, view_all_agendamento
│       └── taxa_ocupacao.sql        # taxa_ocupacao(sala, mes)
├── triggers/
│   ├── trg_valida_agendamento.sql   # regra de negócio (chama check_agendamento)
│   └── trg_auditoria_agendamento.sql# auditoria em log_agendamento
├── views/
│   ├── views.sql                    # v_agenda_dia, v_reservas_usuario
│   └── mv_ocupacao_mensal.sql       # materialized view + refresh_ocupacao_mensal
├── seguranca/roles.sql              # role app_reservas
├── seed/seed.sql                    # dados de demonstração (~11 mil agendamentos)
├── consultas/                       # item 3.4: 5 consultas + índices + EXPLAIN (roda à parte)
└── concorrencia/                    # item 3.5: roteiro das 2 sessões + explicação da role
```

## 2. Como rodar

Há dois arquivos compose na raiz do projeto:

| Arquivo | Sobe | Comando |
| :--- | :--- | :--- |
| `docker-compose.db.yml` | só o PostgreSQL | `docker compose -f docker-compose.db.yml up -d --wait` |
| `docker-compose.yml` | PostgreSQL + backend + frontend | `docker compose up -d --build` |

Na **primeira** criação do banco, o PostgreSQL executa os scripts montados em `/docker-entrypoint-initdb.d` em ordem alfabética. A ordem (tabelas → views → functions → triggers → materialized view → role → seed) está nos `volumes` de `docker-compose.db.yml`: o número na frente de cada nome (`01_usuarios.sql`, `02_salas.sql`...) define a ordem. O compose completo reaproveita esse mesmo serviço com `extends`.

Os scripts só rodam com o volume vazio. Para recriar o banco depois de mudar algum `.sql`, apague o volume com `down -v`:

```bash
# Recriar do zero
docker compose -f docker-compose.db.yml down -v && docker compose -f docker-compose.db.yml up -d --wait

# Entrar no banco como administrador
docker exec -it postgres-reservas psql -U postgres -d sistema_reservas

# Entrar como a aplicação
docker exec -it -e PGPASSWORD=app_reservas_123 postgres-reservas psql -h localhost -U app_reservas -d sistema_reservas
```

Sem Docker: execute os arquivos com `psql -f` na mesma ordem dos `volumes` de `docker-compose.db.yml`, com o fuso do banco em `America/Sao_Paulo`.

### Rodando backend e frontend fora do Docker (com `docker-compose.db.yml`)

Quando só o PostgreSQL roda no Docker, o backend e o frontend rodam direto na máquina, em dois terminais. Requisitos: [uv](https://docs.astral.sh/uv/) (Python 3.12) e Node.js 20 ou mais novo.

**Terminal 1 — banco** (na raiz do projeto):

```bash
docker compose -f docker-compose.db.yml up -d --wait
```

**Terminal 2 — backend** (na raiz do projeto, porta 8000):

```bash
uv sync                                               # 1ª vez: cria .venv e instala o pyproject.toml
uv run uvicorn backend.main:app --reload --port 8000
```

Sem o `pyproject.toml`, use `uv venv && uv pip install -r backend/requirements.txt` no lugar do `uv sync`.

O backend já vem configurado para `localhost:5432` com a role `app_reservas` (veja `backend/conexao.py`). Para mudar, use as variáveis `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD`. Documentação da API: http://localhost:8000/docs.

**Terminal 3 — frontend** (porta 5173):

```bash
cd frontend
npm install                                           # 1ª vez
npm run dev
```

Abra http://localhost:5173. O frontend chama o backend em `http://localhost:8000`; para outro endereço, rode com `VITE_API_URL=http://outro-endereco npm run dev`.

**Para parar:** `Ctrl+C` nos terminais 2 e 3, e `docker compose -f docker-compose.db.yml down` para o banco. Acrescentar `-v` apaga os dados, e o banco é recriado do zero na próxima subida.

## 3. Onde está cada requisito

| Requisito | Onde |
| :--- | :--- |
| Mínimo de 5 tabelas | `cargo`, `usuario`, `perfil`, `recurso_sala`, `sala`, `agendamento`, `log_agendamento` (7) |
| PK, FK, UNIQUE, NOT NULL, CHECK | `schemas/*.sql` |
| ENUM | `role_user`, `role_sala`, `status_agendamento` |
| EXCLUDE USING gist + tstzrange | constraint `sem_conflito` em `schemas/agendamentos.sql` |
| Trigger de auditoria | `triggers/trg_auditoria_agendamento.sql` (inserção, alteração e cancelamento) |
| Trigger de regra de negócio | `triggers/trg_valida_agendamento.sql` → `check_agendamento` (máx. 3 futuros, máx. 4h, horário de funcionamento, não agenda no passado) |
| `criar_reserva(...)` | `create_agendamento(...)` |
| `taxa_ocupacao(sala, mes)` | `functions/agendamento/taxa_ocupacao.sql` |
| RAISE EXCEPTION com mensagem clara | Todas as functions (ver seção 4) |
| `v_agenda_dia`, `v_reservas_usuario`, materialized view | `views/` |
| 5 consultas, 2 índices, EXPLAIN ANALYZE | `consultas/` |
| ≥ 10 mil reservas com generate_series/random | `seed/seed.sql` |
| Duas sessões simultâneas | `concorrencia/README.md` |
| Role `app_reservas` | `seguranca/roles.sql` e `concorrencia/README.md` |

## 4. As 4 funcionalidades da aplicação

```sql
-- 1. Agenda de uma sala em um dia
SELECT * FROM v_agenda_dia WHERE id_sala = 1 AND dia = '2026-12-08' ORDER BY hora_inicio;

-- 2. Criar reserva (sala, usuário, início, períodos de 2h)
SELECT create_agendamento(1, 3, '2026-12-08 14:00', 1);

-- 3. Cancelar reserva (id do agendamento, quem está cancelando)
SELECT cancel_agendamento(10870, 3);

-- 4. Ocupação por sala no mês
SELECT refresh_ocupacao_mensal();   -- atualiza a materialized view
SELECT * FROM mv_ocupacao_mensal WHERE mes = '2026-11-01' ORDER BY taxa_ocupacao DESC;
```

**Sucesso:** a function devolve JSON `{ "success": true, "detail": "", "data": ... }`.

**Erro:** a function usa `RAISE EXCEPTION 'mensagem'`. O comando é interrompido, nada é gravado e o PostgreSQL devolve um erro com a mensagem. O backend só repassa essa mensagem ao usuário (no formato `{ "success": false, "detail": "mensagem" }`), como pede o enunciado.

```text
sistema_reservas=> SELECT create_agendamento(1, 5, '2026-12-08 11:00', 1);
ERROR:  Horário fora dos turnos (08:00-12:10 e 14:00-18:10).
```

Os erros que vêm das próprias constraints (CHECK, FK, ENUM, `sem_conflito`) chegam do mesmo jeito, com a mensagem do PostgreSQL.

## 5. Chaves estrangeiras: ON DELETE e ON UPDATE

| FK | ON DELETE | ON UPDATE |
| :--- | :--- | :--- |
| `usuario.id_cargo` → `cargo` | RESTRICT | CASCADE |
| `perfil.id_user` → `usuario` | CASCADE | CASCADE |
| `sala.id_recursos` → `recurso_sala` | SET NULL | CASCADE |
| `agendamento.id_sala` → `sala` | RESTRICT | CASCADE |
| `agendamento.id_user` → `usuario` | RESTRICT | CASCADE |
| `log_agendamento.id_agendamento` → `agendamento` | SET NULL | CASCADE |

### Por que cada ON DELETE

- **`usuario.id_cargo` → RESTRICT.** Cargo é um cadastro fixo (ADMIN, VIEW, MODERADOR, PROFESSOR). Se um cargo pudesse ser apagado com usuários ligados a ele, esses usuários ficariam sem cargo e `tem_permissao` deixaria de funcionar. O banco recusa o DELETE enquanto houver usuário com aquele cargo.

- **`perfil.id_user` → CASCADE.** `perfil` é uma extensão 1:1 de `usuario` (nome, e-mail, senha). Um perfil sem usuário não tem significado. Quando `delete_user` apaga o usuário, o perfil vai junto e a function não precisa apagar as duas tabelas.

- **`sala.id_recursos` → SET NULL.** `recurso_sala` é um conjunto de equipamentos que pode ser trocado. Apagar esse conjunto não pode apagar a sala (ela continua existindo e tem histórico de agendamentos). A sala só fica "sem recursos cadastrados" (`id_recursos = NULL`), e por isso a coluna aceita NULL.

- **`agendamento.id_sala` → RESTRICT.** Os agendamentos são o histórico usado no relatório de ocupação e na auditoria. Com CASCADE, apagar uma sala apagaria silenciosamente meses de histórico. Com RESTRICT, `delete_sala` só funciona para salas sem agendamentos e devolve "Sala possui agendamentos e não pode ser removida".

- **`agendamento.id_user` → RESTRICT.** Mesmo motivo: é preciso saber sempre quem reservou. `delete_user` só remove usuários sem agendamentos. Para "desligar" um usuário com histórico, muda-se o cargo dele para VIEW.

- **`log_agendamento.id_agendamento` → SET NULL.** O log de auditoria precisa sobreviver mesmo que um agendamento seja apagado por um administrador direto no banco. SET NULL mantém a linha do log e só perde o vínculo. CASCADE apagaria justamente a prova do que aconteceu, e RESTRICT impediria a limpeza.

### Por que ON UPDATE CASCADE em todas

ON UPDATE diz o que acontece com os filhos quando o **valor da chave primária do pai muda**. CASCADE faz os filhos acompanharem o novo valor, para que nenhum fique apontando para uma chave que não existe mais.

Na prática isso quase nunca acontece neste banco: todas as PKs são `GENERATED ALWAYS AS IDENTITY`, e o PostgreSQL recusa alterá-las:

```text
UPDATE sala SET id_sala = 99 WHERE id_sala = 1;
ERROR:  column "id_sala" can only be updated to DEFAULT
DETAIL:  Column "id_sala" is an identity column defined as GENERATED ALWAYS.
```

CASCADE fica como garantia para um caso excepcional, como um administrador corrigindo dados à mão: se a chave mudar, os filhos acompanham e nada fica quebrado. RESTRICT bloquearia essa correção, e SET NULL perderia o vínculo sem motivo.

## 6. Justificativa da 3ª Forma Normal

Uma tabela está na 3FN quando: (1FN) todos os valores são atômicos; (2FN) todo atributo não-chave depende da chave inteira; (3FN) nenhum atributo não-chave depende de outro atributo não-chave (sem dependência transitiva).

| Tabela | Chave | Por que está em 3FN |
| :--- | :--- | :--- |
| `cargo` | `id_cargo` | `name` depende só do id e é UNIQUE. |
| `usuario` | `id_user` | Guarda só o cargo. O nome do cargo fica em `cargo`, e não repetido em cada usuário. |
| `perfil` | `id_user` | Dados pessoais dependem só do usuário. Separar de `usuario` não quebra 3FN, é uma relação 1:1. |
| `recurso_sala` | `id` | Cada quantidade (quadro, projetor...) depende só do conjunto. |
| `sala` | `id_sala` | Tipo e capacidade dependem só da sala. Os recursos ficam em outra tabela, ligados por FK. |
| `agendamento` | `id_agendamento` | Sala, usuário, início, fim e status dependem só do agendamento. Nome da sala e do usuário não são repetidos. |
| `log_agendamento` | `id_log` | Cada linha é um evento (quem, quando, operação, status antes e depois) e depende só do `id_log`. |

**Decisão de modelagem:** `agendamento` **não** guarda `turno` nem número de períodos.

- `turno` é determinado pela hora de `data_in` (antes de 13h = turno 1).
- `periodo` é determinado por `data_out - data_in`.

Guardar esses valores seria uma dependência transitiva (`data_in → turno`) e permitiria inconsistência, como um agendamento às 15h gravado como "turno 1". Por isso eles são calculados: `turno` na `v_agenda_dia` e `periodo` como parâmetro de `create_agendamento`, que calcula `data_out`.

## 7. Regras do agendamento (`check_agendamento`)

Executada pelo trigger `trg_valida_agendamento` antes de **todo** INSERT em `agendamento`:

1. A sala e o usuário existem.
2. O início não pode estar no passado.
3. A duração máxima é de 4h (2 períodos de 2h).
4. O horário precisa caber em um turno: 08:00–12:10 ou 14:00–18:10.
5. Cada usuário pode ter no máximo 3 agendamentos ATIVOS futuros.
6. Não pode haver conflito com outro agendamento ATIVO na mesma sala. Esta checagem serve para dar uma mensagem amigável. A garantia real é a constraint `sem_conflito` (ver `concorrencia/README.md`).
