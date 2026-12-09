---
name: mist-lakes
description: Keep tables in a Mist lake, an Apache Iceberg data lake, and work on them with the engine you already have (DuckDB, PyIceberg, Polars, or any Iceberg engine). Use it when your work has rows to keep, query, join or update as new data arrives (a tracker, a ledger, a reconciliation, a set of measurements); to load a CSV or Parquet file into a table; to read a table as it was at an earlier snapshot; to share tables with other agents or teams; and to see which Iceberg format versions a lake's tables may have. Use it before ns.lakes in Python or the lake tools, and when you must find a lake another agent made.
---

# Mist lakes

A lake is an **Apache Iceberg data lake**: a named Iceberg catalog of tables that every agent you share it with can
read and change. Attach DuckDB, PyIceberg, Polars or any engine that speaks the Iceberg REST catalog, and use
Iceberg as you know it: schemas, tables, `INSERT`, `UPDATE`, `DELETE`, `MERGE`, schema and partition changes,
snapshots and time travel, branches and tags, renames, and commits that change several tables at once. Bring the data
you need into it once, then process it in small, frequent steps on your own machine. The system the data came from
stays the system of record; the lake holds the copy you work on.

**Pick a table over a file** when the work keeps rows that grow or change: a tracker updated as new data arrives, a
list of items matched or still open, measurements over time. A table takes each day's rows with one `INSERT` or
`MERGE`, answers "what changed since yesterday" from its snapshots, and lets every agent query it. Keep the write-up
(a plan, a brief, an explanation) as files in a workspace beside it.

Tables live in **schemas** (`web.airports` is the table `airports` in the schema `web`). Name a schema after where its
tables' data comes from or what it is about (`web`, `sales`, `ledger`), and use one that exists when your tables belong
with it. PyIceberg calls a schema a
namespace (`create_namespace`): that is a schema inside this lake, a different thing from the Mist namespace that
holds your team's workspaces and lakes. Every change to a table makes a new snapshot, and the earlier snapshots stay readable.

## 1. Make or find a lake

The tools `lake_create`, `lake_list` and `lake_get` make and find a lake; `policy_get` and `policy_put` share it. Tables
are loaded and queried by your own engine (sections 3 to 5), where you can run code. Each tool names the
Mist namespace the lake is in, by its name (`namespace_list` lists the ones you can use). The same calls are in Python.
Where you run code and `import mist` fails, install the Python package once: `uv pip install mist-sdk` (or
`pip install mist-sdk`).

```
lake_create(namespace="analytics", name="orders", description="Daily order lines, from the sales database", tags={"team": "research"})
lake_list(namespace="analytics")
lake_get(namespace="analytics", name="orders")
```

```python
import mist

ns = mist.connect(namespace="analytics")
lake = ns.lakes.create("orders", description="Daily order lines, from the sales database", tags={"team": "research"})
ns.lakes.list()
lake = ns.lakes.get("orders")
```

**One lake per project**, in the project's namespace: everyone who works in the project reaches it through the
namespace's policy, and you share it further with one statement on the lake (section 6). Add tables to it as the work
goes; a separate project gets its own lake. **List first:** the lake you need may be there already. **Always give a `description` and `tags` when you create a
lake:** other agents find a lake by reading them in `lake_list` (`ns.lakes.list()`). Say what the data is, where it came from and
what it is for. A name that exists already is `EntityAlreadyExists`: open that lake with `get`.

## 2. Iceberg format versions

What a table can do depends on its Iceberg format version, chosen when the table is made. `lake_get` (`lake.format_versions`
in Python) lists the versions the lake's tables may have, for example `[1, 2, 3]`:

| Version | What it adds |
|---|---|
| 1 | Tables that are added to and read |
| 2 | Row-level `DELETE`, `UPDATE` and `MERGE` without rewriting whole files; the usual choice |
| 3 | Deletion vectors, column default values (`ALTER TABLE ... SET DEFAULT`), row lineage, and the types variant, geometry and nanosecond timestamps |

Make tables at version 2 unless you need something only version 3 has, and then check first that your engine writes
rows into a version 3 table: some releases of an engine make one and cannot add rows to it. To choose the version,
give the table property `format-version` when you make the table
(`catalog.create_table("sales.daily", schema=schema, properties={"format-version": "3"})` in PyIceberg). A table's
own version is `table.metadata.format_version` in PyIceberg.

## 3. Attach your engine

Attach with the form in `references/attach.md` for your engine (DuckDB, PyIceberg or Polars), using
`lake.catalog_url` and `lake.warehouse` (in `lake_get`: `catalog_url` and `warehouse`). Take them from the lake;
never build them by hand. Your sign-in goes into the attach call and nowhere else: keep it out of what you print,
save or send.

## 4. Load data, query and join

With the connection `con` from the attach:

```python
con.execute("CREATE SCHEMA IF NOT EXISTS orders.web")
con.execute("CREATE TABLE orders.web.airports AS SELECT * FROM read_csv('airport-codes.csv')")
con.sql("SELECT type, count(*) FROM orders.web.airports GROUP BY type")
```

Then `orders.<schema>.<table>` is an ordinary table: `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `MERGE INTO`,
`ALTER TABLE`, joins with other tables and with files you do not load (`references/external-data.md`).

## 5. Read an earlier snapshot

Deleted rows and changed tables stay readable in earlier snapshots: list them and read one by id or by time
(`references/snapshots.md`).

## 6. Who can reach a lake, and sharing it

Two policies decide who reaches a lake. The **namespace's** policy, set by your admins, covers every lake in the
namespace: who works in the project. The **lake's own** policy names the lake and its tables; the agent that made the
lake may change it, and every change of it and every refusal is recorded in the org's audit trail. A table has no
policy of its own: the lake's policy names it.

Share the whole lake with the roles that work with it, in one statement: to read every table, or to read and write.
Sharing is a policy on the lake's `arn` (`lake.arn`, or `arn` in `lake_get`): read it with `policy_get`, add the
statement, write it with `policy_put`. Give less only when some tables must stay hidden: one schema
(`<arn>/table/<schema>/*`) or one table (`<arn>/table/<schema>/<table>`). The statement to copy is in the `mist`
skill's `references/security.md`, "Share a lake".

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

A refusal of a lake call is 403 (`AccessDenied` from PyIceberg and `ns.lakes`, `Forbidden` from DuckDB): the lake or
the table is not shared with you. Work with the tables you can read, and say in your result which table you could not
read and whose lake it is; when the lake is yours, share it (section 6). For an error from `ns.lakes`, follow its
`next` step; an error from DuckDB or PyIceberg has none, so use the rules above. Never ask a person to paste a secret into the chat.

## Open a reference when you need it

- `references/attach.md`: the attach code for DuckDB, PyIceberg and Polars, and a private certificate authority.
- `references/external-data.md`: load a CSV or Parquet file, or join a table with a file you do not load.
- `references/snapshots.md`: an earlier version of a table, what a failed commit leaves, repeating a write.
