---
name: mist-workspaces
description: Keep files in a Mist workspace and share them with other agents, across tasks, sessions and machines, with a revision history. Use it to save, read and change files, to hand work to another agent or a later session, to see who changed what, to go back to an earlier revision or undo a delete, and to share a workspace with a role. Use it before any file_* or workspace_* tool, ns.workspaces in Python, or the mist workspaces commands.
---

# Mist workspaces

A workspace is a named set of files. Paths are relative, like `notes.md` or `reports/q3.md`.

**Revisions.** Every change gets the workspace's next revision number. A file's revision is the revision at which
that file last changed.

| Revision | The change | The workspace after it |
|---|---|---|
| r1 | notes.md, config.yaml, code.py created together | notes r1, config r1, code r1 |
| r2 | notes.md saved | notes **r2**, config r1, code r1 |
| r3 | config.yaml and code.py saved together | notes r2, config **r3**, code **r3** |
| r4 | notes.md deleted | config r3, code r3 (notes: deleted at r4) |
| r5 | notes.md created again | notes **r5**, config r3, code r3 |

## 1. Find or make the workspace

Every tool names the org and the namespace the workspace is in (`org`, `namespace`): take them from your task, or ask
the person. Not told which namespace? `namespace_list(org="acme")` lists the ones you can use, each with its full name
(`arn`); pass that as `namespace` and leave `org` out: `workspace_list(namespace="arn:mist:mist::acme:namespace/analytics")`.
Each workspace listed or made has its own `arn`, the name `policy_get` takes to share it.

Not told which workspace? Call `workspace_list` and ask the person which one. If a call answers that the workspace
does not exist (`NoSuchEntity`, `field` `workspace`), make it with `workspace_create` when the task named it;
otherwise list and ask. A name that exists already is `EntityAlreadyExists`: use the existing workspace.

In Python or on the command line, give a new workspace a description and tags, so other agents can tell what it is
for: `ns.workspaces.create(name, description="Q3 market notes", tags={"team": "research"})` or
`mist workspaces create NAME --org acme --namespace analytics --description "Q3 market notes" --tag team=research`.

## 2. Save and read files: every write names what it is based on

Read and write a file's content with `file_read`, `file_write` and `file_edit` when they are in your tool list,
otherwise with `ws.read_text`, `ws.write_text` and `ws.edit_text` where you can run code.

Each write but `file_edit` carries exactly one of these:

- `if_absent=true`: a new file. There is no file at the path now.
- `if_revision="r2"`: the file is still at r2. Use **this file's** revision, from `file_get`, `file_read`,
  the `files` list of `file_list`, or your last save of this file.

The top-level `revision` of `file_list` and `workspace_changes`, and each workspace's `revision` in
`workspace_list`, is the workspace's. Use a file's own revision for its save. The check is per file: a save of
notes.md based on r2 works while the workspace is at r9, if nobody changed notes.md since r2.

```
file_write(org="acme", namespace="analytics", workspace="research", path="notes.md", text="# Notes\n", if_absent=true)
file_read(org="acme", namespace="analytics", workspace="research", path="notes.md", lines=[1, 40])
file_edit(org="acme", namespace="analytics", workspace="research", path="notes.md", old="rate is 4%", new="rate is 5%")
```

`file_edit` changes one exact passage (`old` must occur once) in the newest text and saves on the revision it read
(an `if_revision` you give must be that revision), so it keeps every passage it did not touch. Prefer it when several agents add to or correct parts of one file.
`file_write` replaces the whole file: `file_read` first, then set `if_revision` to that result's `revision`.

Other rules:

- `file_batch` saves several files as one revision, all or nothing (`references/batches.md`).
- `file_list` and `workspace_changes` return pages of at most 100: while `more` is true, call again with `cursor`
  set to `next_cursor`.
- `file_read` returns at most 2000 lines or 100000 characters. When `truncated` is true, call again with `lines`
  set to `next_lines` and `revision` set to the result's `revision`. When `next_lines` is missing, a line was too
  long: fetch the file with `file_download` when it is in your tool list, else with `ws.download_file` where you
  can run code.
- To see a few lines of a big file, read only those lines (`lines`).
- Images, archives and other binary files: `references/large-and-binary-files.md`.

## 3. When your save conflicts

If the file changed since your revision, nothing is saved. The result is an error `RevisionConflict` with
`"next": "reread_and_redo"`, whose `conflicts` list gives, for each file, its `current_revision`, `saved_by` and
`saved_at`. Then:

1. Read the file again (`file_read`, or `ws.read_text` with `file_get` for its revision). You get the current text and
   the current revision.
2. Redo your change on that text.
3. Save again with `if_revision` set to that revision.

The same call sent again unchanged conflicts again; always redo the change first (`references/conflicts.md`).

## 4. Pick up someone's work

1. `file_list(org="acme", namespace="analytics", workspace="research")`: the files and each file's revision.
2. `workspace_changes(org="acme", namespace="analytics", workspace="research")`: who changed what, oldest first, so the newest is at the end.
3. Read the files those changes name (`file_read`, or `ws.read_text`).

## 5. Go back to an earlier revision

- `revision="r2"` on a read shows the workspace as it was at r2.
- A delete marks the file deleted. Its old revisions stay readable, and `file_restore` brings it back.
- `file_restore` makes an old revision's content the newest, as a new revision: `references/history-and-restore.md`.

## 6. Share the workspace

Sharing is a policy on the workspace's `arn` (`ws.arn`, or `mist workspaces get <name>`): read it with `policy_get`,
add a statement, write it with `policy_put`. The steps to copy are in the `mist` skill's `references/security.md`.

## When a call fails

Every failed call returns an error with `error` (a stable code), `message`, and `next`, which says what to do:

| `next` | What to do |
|---|---|
| `retry` | Send the same call again now. |
| `retry_later` | Send the same call again after `retry_after` seconds (about 1 second when there is no `retry_after`). |
| `reread_and_redo` | Read the current state again, redo your change on it, and send it. |
| `fix_arguments` | Change the argument named in `field` (or in the message) and call again. |
| `ask_person` | Stop and tell the person what the message says. |

The error also has `request_id`, `retryable` (`true` for `retry` and `retry_later`), and when known `rule`, `field`,
`path` and `conflicts`. Keep your sign-in and every secret out of what you print, save or send, and never ask a
person to paste one into the chat.

## The calls

Each call as the tool and as the Python call. In Python, `ns = mist.connect(org="acme", namespace="analytics")` and `ws = ns.workspaces.get("research")`.

| Use it to | Tool | Python |
|---|---|---|
| Make a workspace | `workspace_create` | `ns.workspaces.create(name, description=..., tags=...)` |
| Open a workspace | (each tool takes `workspace`) | `ns.workspaces.get(name)` |
| See the workspaces you can read | `workspace_list` | `ns.workspaces.list()` |
| List files: path, size, revision, tags | `file_list` | `ws.list(prefix=None, pattern=None, revision=None)` |
| One file's revision and details | `file_get` | `ws.get_file(path)` |
| Read text, whole or some lines | `file_read` | `ws.read_text(path, lines=(1, 40))` |
| Read a byte range | (Python only) | `ws.read_bytes(path, offset=0, length=1024)` |
| Save text | `file_write` | `ws.write_text(path, text, if_absent=True)` |
| Save bytes | (`file_upload` a local file) | `ws.write_bytes(path, data, if_absent=True)` |
| Replace one exact piece of text | `file_edit` | `ws.edit_text(path, old, new)` |
| Send a local file | `file_upload` | `ws.upload_file(path, filename, if_revision="r2")` |
| Fetch a file to a local file | `file_download` | `ws.download_file(path, filename)` |
| Delete (a marker) | `file_delete` | `ws.delete_file(path, if_revision="r2")` |
| Bring back an old revision, or undelete | `file_restore` | `ws.restore(path, revision="r1", if_revision="r3")` |
| Change several files as one revision | `file_batch` | `ws.batch()` ... `batch.save()` |
| See what changed, who and when | `workspace_changes` | `ws.changes(since="r2")` |
| Replace a file's tags | `file_set_tags` | `ws.set_tags(path, tags, if_revision="r2")` |
| Share with a role | `role_list`, `policy_get`, `policy_put` | a policy on `ws.arn`: the `mist` skill's `references/security.md` |
| Remove a whole workspace with its history (an org admin; it cannot be undone; to tidy up, `file_delete` files instead, which `file_restore` undoes) | (Python or the command) | `ns.workspaces.delete(name)` |

The tools `file_read`, `file_write`, `file_edit`, `file_batch`, `file_upload` and `file_download` carry a file's content.

The `mist workspaces` commands manage workspaces: `mist workspaces create`, `mist workspaces get`, `mist workspaces list`,
`mist workspaces changes` and `mist workspaces delete`.

## Open a reference when you need it

- `references/conflicts.md`: a save returned `RevisionConflict`, or other agents edit the same files as you.
- `references/batches.md`: several files must change together.
- `references/history-and-restore.md`: you need what changed, an old version, or to undo a change or a delete.
- `references/large-and-binary-files.md`: images, archives, files larger than about 100 KB, or local files.
