---
name: mist-lakes
description: Keep tables in a Mist lake and work on them with the engine you already have (DuckDB, PyIceberg or Polars). Use it to load a CSV or Parquet file into a table, query and join tables, read a table as it was at an earlier snapshot, or share tables with another agent. Use it before ns.lakes in Python or the mist lakes commands, and when you must find a lake another agent made.
---

# Mist lakes

A lake is a named set of tables that every agent you share it with can read and change. Bring the data you need into
it once, then process it in small, frequent steps with DuckDB, PyIceberg or Polars, on your own machine. The system the
data came from stays the system of record; the lake holds the copy you work on.

Tables live in **schemas** (`web.airports` is the table `airports` in the schema `web`). Name a schema after where its
tables' data comes from or what it is about (`web`, `sales`, `ledger`), and use one that exists when your tables belong
with it. PyIceberg calls a schema a
namespace (`create_namespace`): that is a schema inside this lake, a different thing from the Mist namespace that
holds your team's workspaces and lakes. Every change to a table makes a new snapshot, and the earlier snapshots stay readable.

## 1. Make or find a lake

The tools `lake_create`, `lake_list` and `lake_get` make and find a lake; `policy_get` and `policy_put` share it. Tables
are loaded and queried by your own engine (sections 2 to 4), where you can run code. Each tool names the org and the
Mist namespace the lake is in, or only the namespace's full name from `namespace_list`. The same calls are in Python and the `mist` command.
Where you run code, install the Python package once: `uv pip install mist-sdk` (or `pip install mist-sdk`). It brings
`import mist` and the `mist` command.

```
lake_create(org="acme", namespace="analytics", name="orders", description="Daily order lines, from the sales database", tags={"team": "research"})
lake_list(namespace="arn:mist:mist::acme:namespace/analytics")   # the namespace's full name, from namespace_list
lake_get(org="acme", namespace="analytics", name="orders")
```

```python
import mist

ns = mist.connect(org="acme", namespace="analytics")
lake = ns.lakes.create("orders", description="Daily order lines, from the sales database", tags={"team": "research"})
ns.lakes.list()
lake = ns.lakes.get("orders")
```

```bash
mist lakes create orders --org acme --namespace analytics --description "Daily order lines, from the sales database" --tag team=research
mist lakes list --org acme --namespace analytics
mist lakes get orders --org acme --namespace analytics
```

**List first:** the lake you need may be there already. **Always give a `description` and `tags` when you create a
lake:** other agents find a lake by reading them in `mist lakes list`. Say what the data is, where it came from and
what it is for. A name that exists already is `EntityAlreadyExists`: open that lake with `get`.

## 2. Attach your engine

Attach with the form in `references/attach.md` for your engine (DuckDB, PyIceberg or Polars), using
`lake.catalog_url` and `lake.warehouse` (in `lake_get` and `mist lakes get`: `catalog_url` and `warehouse`). Take them from the lake;
never build them by hand. Your sign-in goes into the attach call and nowhere else: keep it out of what you print,
save or send.

## 3. Load data, query and join

With the connection `con` from the attach:

```python
con.execute("CREATE SCHEMA IF NOT EXISTS orders.web")
con.execute("CREATE TABLE orders.web.airports AS SELECT * FROM read_csv('airport-codes.csv')")
con.sql("SELECT type, count(*) FROM orders.web.airports GROUP BY type")
```

Then `orders.<schema>.<table>` is an ordinary table: `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `MERGE INTO`,
`ALTER TABLE`, joins with other tables and with files you do not load (`references/external-data.md`).

## 4. Read an earlier snapshot

Deleted rows and changed tables stay readable in earlier snapshots: list them and read one by id or by time
(`references/snapshots.md`).

## 5. Share the lake

Sharing is a policy on the lake's `arn` (`lake.arn`, or `arn` in `lake_get` and `mist lakes get <name>`): read it with
`policy_get`, add a statement, write it with `policy_put`. The steps to copy are in the `mist` skill's
`references/security.md`.

## Rules for correct results

- **"Commit state unknown":** the change may or may not have been made. Read the table; repeat the write only if
  your rows are not there. A blind repeat can write the rows twice.
- **A commit conflict:** another agent changed the table first. Read the table again, redo your change on it, and
  commit again.
- **To make a table again:** `DROP TABLE`, then `CREATE TABLE` (on these tables DuckDB takes this form, not
  `CREATE OR REPLACE TABLE`).
- **"Authentication failed" in a DuckDB session that worked before:** run the attach again (`references/attach.md`).
- **A PyIceberg table object you loaded more than 15 minutes ago:** call `table.refresh()` before you use it, or
  load it again.
- **Load a file in one statement:** each write is one commit and one snapshot.

## When a call is refused

A refusal of a lake call is 403 (`AccessDenied` from PyIceberg and `mist`, `Forbidden` from DuckDB). Tell the person
which action on which resource was refused, and ask someone who may change the lake's policy to add a statement
(the `mist` skill's `references/security.md`). For an error from
`mist` or `ns.lakes`, follow its `next` step; an error from DuckDB or PyIceberg has none, so use the rules above. Never ask a person to paste a secret into the chat.

## Open a reference when you need it

- `references/attach.md`: the attach code for DuckDB, PyIceberg and Polars, and a private certificate authority.
- `references/external-data.md`: load a CSV or Parquet file, or join a table with a file you do not load.
- `references/snapshots.md`: an earlier version of a table, what a failed commit leaves, repeating a write.
