# Item 3.5 — Transações, concorrência e segurança

## Parte 1 — Dois usuários tentando o mesmo horário ao mesmo tempo

### O problema

`check_agendamento` faz um `SELECT` para ver se já existe agendamento naquele horário. Isso **não basta** quando duas pessoas reservam ao mesmo tempo:

```text
tempo   Sessão A (Ana)                        Sessão B (Bruno)
  1     BEGIN
  2     SELECT ... conflito? -> não
  3     INSERT (ainda sem COMMIT)
  4                                           BEGIN
  5                                           SELECT ... conflito? -> NÃO (!)
  6                                           INSERT ...
```

No passo 5, B não enxerga o INSERT de A porque **A ainda não deu COMMIT**. O PostgreSQL usa MVCC: cada transação só vê o que já foi confirmado. Se a proteção fosse só o `SELECT`, as duas reservas seriam gravadas.

### A solução: constraint `sem_conflito`

```sql
CONSTRAINT sem_conflito EXCLUDE USING gist (
    id_sala WITH =,
    tstzrange(data_in, data_out) WITH &&
) WHERE (status = 'ATIVO')
```

Ela quer dizer: "não pode haver duas linhas ATIVAS com o **mesmo** `id_sala` **e** intervalos que **se sobrepõem** (`&&`)". O índice GiST por trás dela enxerga **também as linhas ainda não confirmadas** de outras transações. Então, no passo 6:

1. O INSERT de B encontra no índice a linha de A, que conflita mas ainda não foi confirmada.
2. B **fica esperando** A terminar (espera do tipo `Lock / transactionid`).
3. Se A der **COMMIT**, o INSERT de B falha com o erro da constraint: `conflicting key value violates exclusion constraint "sem_conflito"`.
4. Se A der **ROLLBACK**, a linha de A deixa de existir e o INSERT de B é gravado.

O erro do caso 3 cita a constraint `sem_conflito` e não a mensagem do `check_agendamento` ("Já existe agendamento nessa sala nesse horário."). Isso prova que quem barrou foi a constraint e não o `SELECT`.

`btree_gist` é necessária porque o GiST, sozinho, não sabe comparar inteiros com `=`. A extensão adiciona isso para que `id_sala WITH =` funcione no mesmo índice que o range.

### Roteiro da demonstração

Precisa de 3 terminais e de um banco **recém-criado** (`docker compose -f docker-compose.db.yml down -v && docker compose -f docker-compose.db.yml up -d --wait`). Os terminais A e B entram como a aplicação:

```bash
docker exec -it -e PGPASSWORD=app_reservas_123 postgres-reservas psql -h localhost -U app_reservas -d sistema_reservas
```

O terminal C entra como administrador, só para observar:

```bash
docker exec -it postgres-reservas psql -U postgres -d sistema_reservas
```

#### Cenário 1 — A confirma e B é bloqueado

| Passo | Terminal | Comando |
| :-: | :-: | :--- |
| 1 | A | `BEGIN;` |
| 2 | A | `SELECT create_agendamento(3, 4, CURRENT_DATE + 1 + TIME '14:00', 1);` |
| 3 | B | `BEGIN;` |
| 4 | B | `SELECT create_agendamento(3, 5, CURRENT_DATE + 1 + TIME '14:00', 1);` → **trava** |
| 5 | C | `SELECT pid, usename, wait_event_type, wait_event, left(query, 60) FROM pg_stat_activity WHERE usename = 'app_reservas';` |
| 6 | A | `COMMIT;` → B destrava na hora |
| 7 | B | `COMMIT;` (a transação de B deu erro, então o PostgreSQL responde `ROLLBACK`) |

Resultado real.

Passo 2 (A):

```text
{"success" : true, "detail" : "", "data" : {"id_agendamento":10956, "id_sala":3, ... "hora_inicio":"14:00:00", ... "usuario":"Ana", "status":"ATIVO"}}
```

Passo 5 (C), enquanto B espera:

```text
 pid |   usename    | wait_event_type |  wait_event   |                            query
-----+--------------+-----------------+---------------+--------------------------------------------------------------
  98 | app_reservas | Client          | ClientRead    | SELECT create_agendamento(3, 4, ...            <- A: parado, esperando o COMMIT
 105 | app_reservas | Lock            | transactionid | SELECT create_agendamento(3, 5, ...            <- B: esperando A
```

Passo 6 → resposta de B:

```text
ERROR:  conflicting key value violates exclusion constraint "sem_conflito"
DETAIL:  Key (id_sala, tstzrange(data_in, data_out))=(3, ["2026-12-08 14:00:00-03","2026-12-08 16:00:00-03"))
         conflicts with existing key (id_sala, tstzrange(data_in, data_out))=(3, ["2026-12-08 14:00:00-03","2026-12-08 16:00:00-03")).
```

B ficou parado exatamente até A terminar e só então recebeu a resposta.

#### Cenário 2 — A desiste (ROLLBACK) e B consegue

| Passo | Terminal | Comando |
| :-: | :-: | :--- |
| 1 | A | `BEGIN;` |
| 2 | A | `SELECT create_agendamento(4, 6, CURRENT_DATE + 1 + TIME '08:00', 1);` |
| 3 | B | `BEGIN;` |
| 4 | B | `SELECT create_agendamento(4, 2, CURRENT_DATE + 1 + TIME '08:00', 1);` → **trava** |
| 5 | A | `ROLLBACK;` |
| 6 | B | destrava com sucesso → `COMMIT;` |

Resultado real de B:

```text
{"success" : true, "detail" : "", "data" : {... "id_sala":4, ... "hora_inicio":"08:00:00", ... "usuario":"Marta", "status":"ATIVO"}}
```

#### Conferir a auditoria

No terminal C:

```sql
SELECT id_log, id_agendamento, operacao, status_novo, usuario_banco, create_at
FROM log_agendamento ORDER BY id_log DESC LIMIT 5;
```

Só aparecem as reservas confirmadas. O INSERT que falhou (cenário 1) e o que levou ROLLBACK (cenário 2) não deixam log, porque o log é gravado **na mesma transação** que o agendamento e some junto com ela. `usuario_banco` mostra `app_reservas`.

### Onde está a transação em `create_agendamento`

Toda chamada de function roda dentro de uma transação. Ou a chamada inteira dá certo (validação + INSERT + log de auditoria), ou nada é gravado: qualquer `RAISE EXCEPTION`, seja do `check_agendamento` ou de uma constraint, desfaz tudo o que a chamada já tinha feito.

---

## Parte 2 — Segurança: a role `app_reservas`

### O que o enunciado pede

> "Criar uma role app_reservas com permissão apenas de EXECUTE nas functions e SELECT nas views, sem acesso direto às tabelas."

A aplicação (backend) conecta no banco **como `app_reservas`**, não como `postgres`. Essa role só consegue fazer duas coisas:

| Permissão | Em quê | Significa |
| :--- | :--- | :--- |
| `EXECUTE` | functions | pode **chamar** a function: `SELECT create_agendamento(...)` |
| `SELECT` | views | pode **ler** a view: `SELECT * FROM v_agenda_dia` |

E **nada** nas tabelas: nem `SELECT`, nem `INSERT`, nem `UPDATE`, nem `DELETE`.

### O que é EXECUTE

No PostgreSQL cada tipo de objeto tem seus privilégios. Tabela tem `SELECT/INSERT/UPDATE/DELETE`. Function tem **um só**: `EXECUTE`, a permissão de chamá-la.

```sql
GRANT EXECUTE ON FUNCTION create_agendamento TO app_reservas;
```

Detalhe importante: **toda function nova nasce com EXECUTE liberado para `PUBLIC`** (todo mundo). Por isso `roles.sql` primeiro revoga de todos (`REVOKE EXECUTE ON ALL FUNCTIONS ... FROM PUBLIC`) e depois libera só as que a aplicação precisa. Funções internas como `check_agendamento` e as funções de trigger **não** recebem EXECUTE.

### Se a role não acessa as tabelas, como a function grava nelas?

Pela cláusula `SECURITY DEFINER`, presente em todas as functions liberadas:

```sql
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

| Modo | A function roda com as permissões de... |
| :--- | :--- |
| `SECURITY INVOKER` (padrão) | quem **chamou** (`app_reservas`): o INSERT daria "permission denied" |
| `SECURITY DEFINER` | quem **criou** a function (`postgres`): o INSERT funciona |

É parecido com um caixa eletrônico: o cliente (`app_reservas`) não entra no cofre (tabelas), mas pode apertar os botões (functions), e o caixa, que tem a chave, faz a operação **do jeito que o banco definiu**. O cliente não consegue "pegar dinheiro sem registrar", ou seja, gravar um agendamento sem passar pelas regras.

Views funcionam do mesmo jeito sem precisar de nada extra: por padrão uma view lê as tabelas com as permissões do **dono** da view. Por isso `SELECT` na view basta.

### Por que isso importa

1. **As regras não podem ser contornadas.** Mesmo que o backend tenha um bug ou seja invadido, ele não consegue fazer `INSERT INTO agendamento` direto pulando a validação. Só existe o caminho da function.
2. **Menor privilégio.** Se a senha de `app_reservas` vazar, o atacante não consegue `DELETE FROM agendamento`, `DROP TABLE` nem ler `perfil.hash_senha` (nenhuma view expõe essa coluna).
3. **Auditoria confiável.** O log grava `SESSION_USER`, que continua sendo `app_reservas` mesmo dentro de SECURITY DEFINER (onde `CURRENT_USER` vira `postgres`).

### Demonstração (terminal como `app_reservas`)

```text
sistema_reservas=> SELECT * FROM agendamento LIMIT 1;
ERROR:  permission denied for table agendamento

sistema_reservas=> INSERT INTO agendamento (id_sala, id_user, data_in, data_out) VALUES (1, 3, NOW(), NOW() + INTERVAL '1h');
ERROR:  permission denied for table agendamento

sistema_reservas=> SELECT check_agendamento(1, 3, NOW(), NOW());
ERROR:  permission denied for function check_agendamento

sistema_reservas=> REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
ERROR:  must be owner of materialized view mv_ocupacao_mensal

sistema_reservas=> SELECT refresh_ocupacao_mensal();     -- pela function, pode
sistema_reservas=> SELECT count(*) FROM v_agenda_dia;   -- view, pode
 count
-------
 10947
```

Para conferir as permissões no próprio banco (como `postgres`):

```sql
\dp v_agenda_dia                       -- app_reservas=r  (r = SELECT)
SELECT has_function_privilege('app_reservas', 'create_agendamento(int,int,timestamptz,int)', 'EXECUTE');  -- true
SELECT has_function_privilege('app_reservas', 'check_agendamento(int,int,timestamptz,timestamptz)', 'EXECUTE'); -- false
SELECT has_table_privilege('app_reservas', 'agendamento', 'SELECT');  -- false
```
