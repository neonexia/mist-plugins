# Several files as one change

Open this when several files must change together: a field renamed in a config and in the code, a report and its
chart, a file moved (a new path written and the old path deleted).

`file_batch` saves every operation as one revision. It is all or nothing: if one file's condition fails, nothing is
saved, and the error lists every file that failed. Each operation carries its own condition, as a single save does.
When `file_batch` is not in your tool list, do the same with `ws.batch()` where you can run code (the end of this page).

## The example, with tools

First take each file's own revision from `file_list`'s `files`. The top-level `revision` (r3 here) is the
workspace's; do not use it.

```
file_list(org="acme", namespace="analytics", workspace="research")
```

```json
{"revision": "r3",
 "files": [{"path": "code.py", "revision": "r1", "size": 120, "content_type": "text/x-python", "tags": {}},
           {"path": "config.yaml", "revision": "r1", "size": 14, "content_type": "<guessed from the path>", "tags": {}},
           {"path": "notes.md", "revision": "r3", "size": 41, "content_type": "<guessed from the path>", "tags": {}},
           {"path": "old.py", "revision": "r1", "size": 80, "content_type": "text/x-python", "tags": {}}],
 "next_cursor": null, "more": false}
```

Rename the field `rate` to `rate_pct` in two files and delete `old.py`, as one change:

```
file_batch(org="acme", namespace="analytics", workspace="research", message="rename rate to rate_pct", operations=[
    {"op": "write", "path": "config.yaml", "text": "rate_pct: 4\n", "if_revision": "r1"},
    {"op": "write", "path": "code.py", "text": "RATE = config['rate_pct']\n", "if_revision": "r1"},
    {"op": "delete", "path": "old.py", "if_revision": "r1"}])
```

```json
{"revision": "r4", "at": "2026-11-25T10:05:00Z", "by": "arn:mist:mist::acme:agent/idp/agent-a",
 "message": "rename rate to rate_pct",
 "files": [{"path": "code.py", "revision": "r4", "deleted": false},
           {"path": "config.yaml", "revision": "r4", "deleted": false},
           {"path": "old.py", "revision": "r4", "deleted": true}]}
```

All three files are now at r4. A result lists at most 50 files; `files_more` counts the rest.

## The operations

| op | Fields | Condition |
|---|---|---|
| `write` | `path`, `text`, `content_type`, `tags` | `if_absent` or `if_revision` |
| `upload` | `path`, `filename` (a file on your own disk), `content_type`, `tags` | `if_absent` or `if_revision` |
| `delete` | `path` | `if_revision` |
| `restore` | `path`, `revision` (the old revision to bring back), `tags` | `if_absent` or `if_revision` |
| `set_tags` | `path`, `tags` | `if_revision` |

One operation per path. A new file in a batch uses `"if_absent": true`.

## When a batch conflicts

Nothing was saved. The error's `conflicts` names every file that failed. Read each of those files again, redo your
changes on their current text, and send the whole batch again with their new revisions. The files that did not
conflict keep the revisions you had.

## The same in Python

```python
batch = ws.batch(message="rename rate to rate_pct")
batch.write_text("config.yaml", "rate_pct: 4\n", if_revision="r1")
batch.write_text("code.py", "RATE = config['rate_pct']\n", if_revision="r1")
batch.delete_file("old.py", if_revision="r1")
batch.upload_file("chart.png", "/tmp/chart.png", if_absent=True)
change = batch.save()
print(change.revision)
```

The other operations are `batch.write_bytes(path, data, if_absent=True)`, `batch.restore(path, revision="r1", if_revision="r4")`
and `batch.set_tags(path, {"stage": "final"}, if_revision="r4")`. Nothing is sent until `batch.save()`. If
`batch.save()` fails on a lost connection, call it again: the change is not made twice.

## The operations as the tool `file_batch` takes them

The tool takes the operations as a JSON list:

```json
[{"op": "write", "path": "config.yaml", "text": "rate_pct: 4\n", "if_revision": "r1"},
 {"op": "delete", "path": "old.py", "if_revision": "r1"}]
```
