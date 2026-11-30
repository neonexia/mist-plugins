# History and restore

Open this when you need what changed, an old version of a file, or to undo a bad change or a delete.

Nothing is lost by a save or a delete. Every revision of every file stays readable until an org admin removes the
whole workspace.

The workspace in these examples has this history:

| Revision | The change |
|---|---|
| r1 | notes.md, config.yaml, code.py created together |
| r2 | notes.md saved |
| r3 | config.yaml and code.py saved together |
| r4 | notes.md deleted |
| r5 | notes.md created again |

## What changed

```
workspace_changes(org="acme", namespace="analytics", workspace="research", since="r2")
```

```json
{"revision": "r5",
 "changes": [{"revision": "r3", "at": "2026-11-25T10:01:00Z", "by": "arn:mist:mist::acme:agent/idp/agent-b", "message": "",
              "files": [{"path": "code.py", "deleted": false}, {"path": "config.yaml", "deleted": false}]},
             {"revision": "r4", "at": "2026-11-25T10:02:00Z", "by": "arn:mist:mist::acme:agent/idp/agent-a", "message": "",
              "files": [{"path": "notes.md", "deleted": true}]},
             {"revision": "r5", "at": "2026-11-25T10:03:00Z", "by": "arn:mist:mist::acme:agent/idp/agent-a", "message": "",
              "files": [{"path": "notes.md", "deleted": false}]}],
 "next_cursor": null, "more": false}
```

- `since="r2"` gives only the changes after r2. Leave it out for every change, oldest first.
- `path="config.yaml"` gives only the changes that touched that file.
- The top-level `revision` (r5) is the workspace's newest. Each change's `revision` is the revision it made.

## An old version

Add `revision` to a read to see the workspace as it was then. `config.yaml` at r2 is its r1 content:

```
file_read(org="acme", namespace="analytics", workspace="research", path="config.yaml", revision="r2")
```

```json
{"path": "config.yaml", "revision": "r1", "text": "rate: 4\n", "first_line": 1, "last_line": 1, "truncated": false}
```

`file_list` and `file_get` take `revision` too. A file that did not exist at that revision, or was deleted then,
is not found.

**To save after reading an old revision**, set `if_revision` to the file's revision now. Take it from `file_get`
without `revision`:

```
file_get(org="acme", namespace="analytics", workspace="research", path="config.yaml")
```

```json
{"path": "config.yaml", "revision": "r3", "size": 8, "sha256": "<hex>", "content_type": "<guessed from the path>", "tags": {}, "saved_by": "arn:mist:mist::acme:agent/idp/agent-b", "saved_at": "2026-11-25T10:01:00Z"}
```

So the save is `if_revision="r3"`. Never pass as `if_revision` the `revision` that a read with `revision="r2"`
returns (r1 above): that is the old file's.

## Undo a bad change to a file

`file_restore` makes an old revision's content the newest, as a new revision. Nothing in between is lost.
`revision` must be a revision at which this file was saved (r1 or r3 for config.yaml, not r2): find them with
`workspace_changes` and `path`. The condition is the file's current revision (r3):

```
file_restore(org="acme", namespace="analytics", workspace="research", path="config.yaml", revision="r1", if_revision="r3")
```

```json
{"path": "config.yaml", "revision": "r6", "size": 8, "sha256": "<hex>", "content_type": "<the type it had at r1>", "tags": {}, "saved_by": "arn:mist:mist::acme:agent/idp/agent-a", "saved_at": "2026-11-25T10:06:00Z"}
```

## Bring back a deleted file

A deleted file's revision is the revision of its delete. Find it with `workspace_changes` and `path`:

```
workspace_changes(org="acme", namespace="analytics", workspace="research", path="report.md")
```

Say the result shows `report.md` saved at r7 and deleted at r8. Bring back r7, based on the delete (r8):

```
file_restore(org="acme", namespace="analytics", workspace="research", path="report.md", revision="r7", if_revision="r8")
```

`if_absent=true` in place of `if_revision` also works for a deleted file.

To undo a delete of several files, or a bad change to several files, use `file_batch` (or `ws.batch()`) with `restore`
operations (`batches.md`).

## The same in Python

```python
history = ws.changes(since="r2")
for change in history:
    print(change.revision, change.by, change.message, change.files)
history = history.next()
old = ws.read_text("config.yaml", revision="r2")
ws.restore("config.yaml", revision="r1", if_revision="r3")
```

`history.next()` returns the next page, or None after the last. `ws.list(revision="r2")` lists the workspace at r2.
`ws.changes(cursor=history.next_cursor)` also continues a list.

## The command line

```bash
mist workspaces changes research --org acme --namespace analytics --since r2
```
