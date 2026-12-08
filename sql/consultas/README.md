# Item 3.4 — Consultas e desempenho

Arquivo: [`consultas_e_indices.sql`](consultas_e_indices.sql). Ele **não** roda na criação do banco e deve ser executado depois que o banco estiver populado:

```bash
docker exec -i postgres-reservas psql -U postgres -d sistema_reservas < sql/consultas/consultas_e_indices.sql
```

Os resultados abaixo são de uma execução real com o seed (~11 mil agendamentos). Como o seed usa `random()` e `CURRENT_DATE`, os números mudam um pouco a cada banco criado.

---

## Parte A — 5 consultas analíticas

| # | Técnica exigida | Pergunta que responde |
| :-: | :--- | :--- |
| 1 | JOIN | Quais são os próximos agendamentos, com sala, recursos, usuário e cargo? |
| 2 | GROUP BY + HAVING | Quais usuários cancelaram mais de 300 vezes? |
| 3 | Subconsulta | Quais salas têm mais agendamentos que a média? |
| 4 | CTE (`WITH`) | Quantos agendamentos ativos e cancelados houve em cada um dos últimos 3 meses? |
| 5 | Window function (`RANK() OVER`) | Qual a posição de cada sala dentro do seu tipo? |

### Consulta 1 — JOIN (6 tabelas)

Junta `agendamento`, `sala`, `recurso_sala`, `perfil`, `usuario` e `cargo` para mostrar cada agendamento futuro com todas as informações.

- `INNER JOIN` traz só as linhas que existem nas duas tabelas.
- `LEFT JOIN` em `recurso_sala` mantém a sala mesmo que ela não tenha recursos cadastrados (`id_recursos` NULL). Nesse caso, as colunas de recurso aparecem vazias.

```text
 id_agendamento |        data_in         |  tipo_sala  | projetor | computador | usuario |   cargo
----------------+------------------------+-------------+----------+------------+---------+-----------
          10944 | 2026-12-08 08:00:00-03 | SALA        |        1 |          0 | Carlos  | PROFESSOR
          10959 | 2026-12-08 08:00:00-03 | SALA        |        1 |          0 | Marta   | MODERADOR
          10946 | 2026-12-08 10:00:00-03 | LABORATORIO |        1 |         30 | Bruno   | PROFESSOR
          10947 | 2026-12-09 14:00:00-03 | AUDITORIO   |        2 |          1 | Julia   | PROFESSOR
 ...
```

### Consulta 2 — GROUP BY + HAVING

`GROUP BY` junta as linhas por usuário e `COUNT(*)` conta quantas há em cada grupo.

A diferença que costuma cair em prova: **`WHERE` filtra linhas antes de agrupar, `HAVING` filtra os grupos depois de agrupar.**

- `WHERE age.status = 'CANCELADO'` olha cada agendamento.
- `HAVING COUNT(*) > 300` olha o total de cada usuário. Ele não pode ficar no `WHERE`, porque o total só existe depois do agrupamento.

```text
 usuario | total_cancelados
---------+------------------
 Ana     |              343
 Bruno   |              338
 Carlos  |              337
 Julia   |              331
 Pedro   |              326
```

### Consulta 3 — Subconsulta

A subconsulta (entre parênteses) calcula **um único número**: a média de agendamentos por sala, que é o total dividido pela quantidade de salas. A consulta de fora conta os agendamentos de cada sala e mantém só as salas acima dessa média.

```text
 id_sala | total_agendamentos
---------+--------------------
       9 |                945
       4 |                944
       2 |                941
       5 |                940
      10 |                930
```

### Consulta 4 — CTE (`WITH`)

`WITH ultimos_meses AS (...)` cria uma "tabela temporária com nome" que só existe durante a consulta. Ela separa a consulta em duas etapas:

1. `ultimos_meses`: pega só os agendamentos dos 3 últimos meses fechados e calcula o mês de cada um.
2. O `SELECT` de baixo usa `ultimos_meses` como se fosse uma tabela e conta por mês e status.

A CTE não deixa a consulta mais rápida. A vantagem é a leitura: cada etapa tem um nome.

```text
    mes     |  status   | total
------------+-----------+-------
 2026-09-01 | ATIVO     |   771
 2026-09-01 | CANCELADO |   138
 2026-10-01 | ATIVO     |   782
 2026-10-01 | CANCELADO |   157
 2026-11-01 | ATIVO     |   779
 2026-11-01 | CANCELADO |   112
```

### Consulta 5 — Window function

`RANK() OVER (PARTITION BY tipo_sala ORDER BY COUNT(*) DESC)` numera as salas por quantidade de agendamentos, **recomeçando a contagem em cada tipo de sala**:

- `PARTITION BY tipo_sala`: divide em grupos (auditórios, laboratórios, salas).
- `ORDER BY COUNT(*) DESC`: dentro de cada grupo, quem tem mais fica em 1º.

Diferente do `GROUP BY`, a window function **não junta linhas**: cada sala continua sendo uma linha e só ganha a coluna `posicao`. Se duas salas empatarem, as duas ficam com a mesma posição e a próxima pula um número (1, 1, 3).

```text
  tipo_sala  | id_sala | total_agendamentos | posicao
-------------+---------+--------------------+---------
 AUDITORIO   |       9 |                945 |       1
 AUDITORIO   |      10 |                930 |       2
 LABORATORIO |       5 |                940 |       1
 LABORATORIO |       7 |                924 |       2
 LABORATORIO |       8 |                922 |       3
 LABORATORIO |       6 |                914 |       4
 SALA        |       4 |                944 |       1
 SALA        |       2 |                941 |       2
 SALA        |       3 |                909 |       3
 SALA        |       1 |                908 |       4
```

---

## Parte B — 2 índices e EXPLAIN ANALYZE

### Os índices

```sql
CREATE INDEX idx_agendamento_sala ON agendamento (id_sala, data_in);
CREATE INDEX idx_agendamento_usuario ON agendamento (id_user, data_in);
```

Eles foram escolhidos a partir das duas consultas mais frequentes do sistema:

| Índice | Consulta que ele atende | Onde ela acontece |
| :--- | :--- | :--- |
| `idx_agendamento_sala` | agendamentos de uma sala em uma data | Funcionalidade 1 (`v_agenda_dia`) e a checagem de conflito em `check_agendamento` |
| `idx_agendamento_usuario` | agendamentos futuros de um usuário | Limite de 3 em `check_agendamento` (roda em **todo** INSERT) e `v_reservas_usuario` |

A ordem das colunas importa: primeiro a coluna comparada com `=` (`id_sala`, `id_user`), depois a data. Funciona como uma lista telefônica ordenada por sobrenome e depois por nome: dá para ir direto no "Silva" e, dentro dele, direto no nome.

**O que é o EXPLAIN ANALYZE:** executa a consulta e mostra **como** o PostgreSQL a executou e quanto tempo levou.

- `Seq Scan` = leu a tabela inteira, linha por linha.
- `Index Scan` / `Bitmap Index Scan` = usou um índice para ir direto às linhas certas.
- `Rows Removed by Filter` = linhas lidas e descartadas, ou seja, trabalho desperdiçado.

### Resultado

| Consulta | Antes | Depois | Ganho |
| :--- | :--- | :--- | :--- |
| Agenda da sala 1 em um dia | Seq Scan, 10.949 linhas descartadas, **0,759 ms** | Índice em `id_sala`, 1.064 linhas descartadas, **0,342 ms** | ~2× |
| Agendamentos futuros do usuário 3 | Seq Scan, 10.951 linhas descartadas, **0,852 ms** | Índice em `id_user` + `data_in`, **0,036 ms** | ~24× |

### Antes 1 — agenda de uma sala em um dia

```text
->  Seq Scan on agendamento age  (cost=0.00..359.31 rows=5 width=32) (actual time=0.019..0.729 rows=3 loops=1)
      Filter: ((id_sala = 1) AND ((data_in)::date = (CURRENT_DATE - 10)))
      Rows Removed by Filter: 10949
Execution Time: 0.759 ms
```

Leu as ~11 mil linhas da tabela para encontrar 3.

### Depois 1

```text
->  Bitmap Heap Scan on agendamento age  (cost=28.29..165.30 rows=5 width=32) (actual time=0.070..0.302 rows=3 loops=1)
      Recheck Cond: (id_sala = 1)
      Filter: ((data_in)::date = (CURRENT_DATE - 10))
      Rows Removed by Filter: 1064
      ->  Bitmap Index Scan on idx_agendamento_sala  (cost=0.00..28.29 rows=1067 width=0) (actual time=0.052..0.052 rows=1067 loops=1)
            Index Cond: (id_sala = 1)
Execution Time: 0.342 ms
```

O índice achou direto as 1.067 linhas da sala 1 (`Index Cond: id_sala = 1`), em vez de ler as ~11 mil. Mas a data ainda é filtrada uma por uma (`Filter`).

**Por que o índice não filtrou a data também?** A view compara `data_in::date`, ou seja, transforma a coluna antes de comparar. O índice guarda `data_in` original, e não `data_in::date`, então não consegue usar essa comparação. Regra geral: **aplicar função ou conversão na coluna indexada impede o uso do índice naquela coluna.** Escrevendo a condição sobre a coluna original, o índice filtra as duas coisas:

```sql
WHERE id_sala = 1 AND data_in >= '2026-11-27' AND data_in < '2026-11-28'
```

Mantivemos a view com `dia` porque ela é mais simples de usar na aplicação e o ganho já aparece.

### Antes 2 — agendamentos futuros de um usuário

```text
Aggregate  (cost=331.95..331.96 rows=1 width=8) (actual time=0.844..0.845 rows=1 loops=1)
  ->  Seq Scan on agendamento  (cost=0.00..331.94 rows=6 width=0) (actual time=0.842..0.843 rows=1 loops=1)
        Filter: ((id_user = 3) AND (status = 'ATIVO'::status_agendamento) AND (data_in > now()))
        Rows Removed by Filter: 10951
Execution Time: 0.852 ms
```

### Depois 2

```text
Aggregate  (cost=27.29..27.30 rows=1 width=8) (actual time=0.024..0.025 rows=1 loops=1)
  ->  Bitmap Heap Scan on agendamento  (cost=4.36..27.27 rows=6 width=0) (actual time=0.022..0.023 rows=1 loops=1)
        Recheck Cond: ((id_user = 3) AND (data_in > now()))
        Filter: (status = 'ATIVO'::status_agendamento)
        Heap Blocks: exact=1
        ->  Bitmap Index Scan on idx_agendamento_usuario  (cost=0.00..4.36 rows=7 width=0) (actual time=0.020..0.020 rows=1 loops=1)
              Index Cond: ((id_user = 3) AND (data_in > now()))
Execution Time: 0.036 ms
```

Aqui as duas condições, usuário e data, foram resolvidas dentro do índice (`Index Cond`). Só o `status` ficou como `Filter`, porque não está no índice, mas ele é testado em 1 linha e não em 11 mil.

### Análise

- Com ~11 mil linhas tudo já era rápido (abaixo de 1 ms). O que importa é **como o tempo cresce**: o Seq Scan cresce junto com a tabela (10× mais linhas ≈ 10× mais lento), enquanto o índice continua lendo poucas páginas.
- O índice 2 deixa **todo** agendamento novo mais barato, porque `check_agendamento` faz essa contagem em cada INSERT.
- Custo dos índices: ocupam espaço e cada INSERT ou UPDATE também precisa atualizá-los. Num sistema de reservas há muito mais leitura do que escrita, então compensa.
- Por que não um índice só em `status`? Ele só tem 2 valores (ATIVO e CANCELADO), então um índice nele não separa quase nada e o PostgreSQL nem o usaria.
