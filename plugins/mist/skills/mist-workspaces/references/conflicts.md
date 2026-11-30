# Conflicts

Open this when a save returned `RevisionConflict`, or when other agents edit the same files as you.

A conflict means: someone saved this file after the revision you read. Nothing of your change was saved. Their work
is safe, and so is yours: you still have your change. Read their version, redo your change on it, save again.

## The example, with tools

With `ws.read_text` and `ws.write_text` in place of `file_read` and `file_write`, the steps are the same.

Agent A reads `notes.md` in the workspace `research`.

```
file_read(org="acme", namespace="analytics", workspace="research", path="notes.md")
```

```json
{"path": "notes.md", "revision": "r2", "text": "# Notes\n- rate is 4%\n", "first_line": 1, "last_line": 2, "truncated": false}
```

Agent B saves `notes.md` now (it becomes r3). Then agent A saves, based on r2:

```
file_write(org="acme", namespace="analytics", workspace="research", path="notes.md", text="# Notes\n- rate is 4%\n- source: Q3 report\n", if_revision="r2")
```

The result is an error. Nothing was saved:

```json
{"error": "RevisionConflict",
 "message": "1 file(s) changed since the revision this change was based on, so nothing was saved; read each file in `conflicts` again at its current revision, redo the change and send it again. With the tools: file_read (or file_get) gives each file's current revision; redo the change on it and save with if_revision set to that revision.",
 "next": "reread_and_redo",
 "retryable": false,
 "request_id": "<id>",
 "rule": "revision-conflict",
 "path": "notes.md",
 "conflicts": [{"path": "notes.md", "expected": "r2", "current_revision": "r3", "deleted": false,
                "saved_by": "arn:mist:mist::acme:agent/idp/agent-b", "saved_at": "2026-11-25T10:02:00Z"}]}
```

`next` is `reread_and_redo`: read again, redo, save. Sending the same call again unchanged fails again.

Agent A reads again and gets B's text at r3:

```
file_read(org="acme", namespace="analytics", workspace="research", path="notes.md")
```

```json
{"path": "notes.md", "revision": "r3", "text": "# Notes\n- rate is 5%\n", "first_line": 1, "last_line": 2, "truncated": false}
```

Agent A adds its line to B's text and saves based on r3:

```
file_write(org="acme", namespace="analytics", workspace="research", path="notes.md", text="# Notes\n- rate is 5%\n- source: Q3 report\n", if_revision="r3")
```

```json
{"path": "notes.md", "revision": "r4", "size": 41, "sha256": "<hex>", "content_type": "<guessed from the path>", "tags": {}, "saved_by": "arn:mist:mist::acme:agent/idp/agent-a", "saved_at": "2026-11-25T10:03:00Z"}
```

## What each field tells you

- `expected`: what your call said: a revision, or `"absent"` when you sent `if_absent=true`.
- `current_revision`: the file's revision now. `null` when the path never had a file.
- `deleted: true`: the file was deleted. To bring it back, see `history-and-restore.md`. To make a new file there,
  save with `if_absent=true`.
- `saved_by`, `saved_at`: who changed it, and when. Tell the person if the two changes disagree.

`expected` is `"absent"` and `current_revision` is set: a file already exists at that path. Read it, and decide
whether to change it (with `if_revision`) or to use another path.

## Small changes: file_edit

`file_edit` replaces one exact piece of text. It is the one write that needs no `if_absent` or `if_revision`: it reads
the newest revision itself and saves based on it. It is still safe, because it never replaces text it did not read:
it changes only the one passage `old`, in whatever the file holds now. So when two agents each add a section with
`file_edit`, both succeed and both sections are kept; it conflicts only if someone saves in the moment between its
read and its save. Prefer it when several agents add to or correct parts of the same file.

`file_write` is different: it replaces the whole file, so it must say which revision it replaces (`if_revision`),
and a save after someone else's is the conflict above.

```
file_edit(org="acme", namespace="analytics", workspace="research", path="notes.md", old="rate is 4%", new="rate is 5%")
```

The text in `old` must occur exactly once. If it does not occur exactly once, nothing is saved and the error is
`NoUniqueMatch` with `"next": "fix_arguments"`, `"field": "old"` and `matches`, the number of times it occurs: give
more of the text around it.

## The same in Python

```python
import mist

ns = mist.connect(org="acme", namespace="analytics")
ws = ns.workspaces.get("research")
try:
    ws.write_text("notes.md", "# Notes\n- rate is 4%\n- source: Q3 report\n", if_revision="r2")
except mist.RevisionConflictError as e:  # e.next == "reread_and_redo"
    for c in e.conflicts:
        print(c.path, c.current_revision, c.saved_by)
    notes = ws.get_file("notes.md")
    text = ws.read_text("notes.md", revision=notes.revision)
    ws.write_text("notes.md", text + "- source: Q3 report\n", if_revision=notes.revision)
```

`ws.edit_text("notes.md", "rate is 4%", "rate is 5%")` does the small change in one call.

A file handle remembers its revision. `notes.write_text(...)` saves based on `notes.revision` and returns a new handle
for the new revision. Use the returned handle for the next save: a second save through the old handle is a conflict.

```python
notes = ws.get_file("notes.md")
updated = notes.write_text("# Notes\n- rate is 5%\n")
print(notes.revision, updated.revision)
```
