# Snapshots, time travel and failed commits

Open this when you need an earlier version of a table, to see what a failed write left, or to repeat a write safely.

Every change to a table (create, insert, update, delete, schema change) is one **snapshot**. A table is the newest
snapshot; the earlier ones stay readable. Deleting rows, or changing a table, deletes nothing from the earlier snapshots.

## List the snapshots, read an old one

```python
con.sql("SELECT snapshot_id, timestamp_ms FROM iceberg_snapshots(orders.web.small) ORDER BY timestamp_ms")
```

```sql
SELECT * FROM orders.web.small AT (VERSION => <snapshot_id>);
SELECT * FROM orders.web.small AT (TIMESTAMP => TIMESTAMP '2026-11-26 09:00:00');
```

For example, a table made with 5 rows, then 5 inserted, then 3 deleted has three snapshots, which read 5, 10 and 7
rows. PyIceberg lists the same snapshots, with the same ids:

```python
table = catalog.load_table("web.small")
snaps = sorted(table.inspect.snapshots().to_pylist(), key=lambda s: s["timestamp_ms"])
ids = [s["snapshot_id"] for s in snaps]
old = table.scan(snapshot_id=ids[0]).to_arrow()
```

## A failed write

A write is all or nothing. If a commit fails, the table is still at its last snapshot and nothing of the failed write
is in it. You repeat the write yourself, as the table below says.

| The error | What it means | What to do |
|---|---|---|
| a conflict (`CommitFailedException`) | another agent changed the table first | read the table again, redo your change on it, commit again |
| 503 with `Retry-After` (`ServiceUnavailableException`) | the lake is briefly unavailable; nothing was changed | wait that many seconds, send it again |
| 503 on a table create whose message says the table "was created, but no key could be given for it and it could not be removed" | the table exists | load the table instead of creating it |
| "commit state unknown" (`CommitStateUnknownException`) | the write may or may not have been made | **read the table first**: if your rows are there, stop; if not, send it again |
| 500, 502 or 504 with no `Retry-After` on a create, drop or rename of a table or schema | the change may have been made | **list or load first**: if the table or schema is already there (or already gone), stop; if not, send it again |
| 403 | you may read this lake and not write it, or not use it | ask the person to share it with write access |

After "commit state unknown", always read before you repeat: a blind repeat can put the rows in twice.

```python
table.refresh()
before = len(table.scan().to_arrow())
table.append(data)
```

A PyIceberg table object must be refreshed (`table.refresh()`) before you read it after others may have written, and
after 15 minutes in any case.

## Dropping a table

Dropping a table is allowed (`DROP TABLE orders.web.small`). With PyIceberg, `catalog.drop_table("web.small",
purge_requested=True)` also removes the table's files; there is no way back after that.
