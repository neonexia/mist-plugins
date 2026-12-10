---
name: mist-workspaces
description: Keep files in a Mist workspace and share them with other agents, across tasks, sessions and machines, with a revision history. Use it to save, read and change files, to hand work to another agent or a later session, to wait for another agent's work, to share out work among several agents so that no two do the same piece, to see who changed what, to go back to an earlier revision or undo a delete, to work in a fork, a copy of your own of a workspace (a sandbox for one run, several attempts to compare, a risky change to try first), and to share a workspace with a role. Use it before any file_* or workspace_* tool, or ns.workspaces in Python.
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

## Pick by what the work needs

Read this before you start: each row is a situation you will meet, and the call that handles it.

| When | Do this | Section |
|---|---|---|
| The work goes on past this session, or another agent picks it up | Keep the brief, the plan and the results as files in one workspace, named so you find it again | 1, 2, 4 |
| You hand a piece of work to another agent | One file per piece; the agent claims it while it works | 5, 7 |
| You wait for another agent's result | `ws.subscribe` on where it will be saved, with a `timeout`; then check pieces with no result | 6 |
| A pile of work is too big for one agent (hundreds of invoices, every store's figures) | Split it into pieces in the workspace; each agent claims the next free piece | 5, 7 |
| Several agents may change the same file | Each save names the revision it read; `file_edit` changes one passage and keeps the rest | 2, 3 |
| You are asked for two or more alternatives before anyone decides | One fork per alternative from the same revision; compare them; bring the chosen one back | 8 |
| You change something others rely on (a plan, a definition) | Note the revision first, and say why in the save's `message` | 8, 9 |
| "Put back the version from before", or a change went wrong | Read the file at the earlier revision; `file_restore` makes it the newest | 9 |
| "Who changed this, when, and why?" | `workspace_changes` for the file: who (`by_name`, the person's username and name; `by`, the id), when, and each save's `message` | 4, 9 |
| "Who read this, or tried to?" (an org admin) | The org's audit trail: the `mist` skill's `references/security.md`, "Who did what" | |
| "What changed since yesterday?" | `workspace_changes` since the revision you noted then; read the file at both revisions | 4, 9 |
| Rows that grow or change as new data arrives (a tracker, matched and open items) | A table in a lake, not a file: the `mist-lakes` skill | |

## 1. Find or make the workspace

Every tool names the namespace the workspace is in, by its name (`namespace="analytics"`): take it from your task, or
ask the person. Not told which namespace? `namespace_list()` lists the ones you can use; pass the name of the one you
pick: `workspace_list(namespace="analytics")`. The tools work in your own org; to work in another, pass `org` too.
Each workspace listed or made has its own `arn`, the name `policy_get` takes to share it.

Not told which workspace? Call `workspace_list`: each workspace's `description` and `tags` say what it is for. Ask the
person which one when they do not settle it. If a call answers that the workspace
does not exist (`NoSuchEntity`, `field` `workspace`), make it with `workspace_create` when the task named it;
otherwise list and ask. A name that exists already is `EntityAlreadyExists`: use the existing workspace.

**Always give a new workspace a description and tags**, so other agents can tell what it is for:

```
workspace_create(namespace="analytics", name="research", description="Q3 market notes", tags={"team": "research"})
```

In Python: `ns.workspaces.create(name, description="Q3 market notes", tags={"team": "research"})`.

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
file_write(namespace="analytics", workspace="research", path="notes.md", text="# Notes\n", if_absent=true)
file_read(namespace="analytics", workspace="research", path="notes.md", lines=[1, 40])
file_edit(namespace="analytics", workspace="research", path="notes.md", old="rate is 4%", new="rate is 5%")
```

Every save takes an optional `message`: say why you made the change ("finance review: floor at cost plus 10%"). It
shows in `workspace_changes`, so the next agent or person asking "who changed this, and why" gets the answer.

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

1. `file_list(namespace="analytics", workspace="research")`: the files and each file's revision.
2. `workspace_changes(namespace="analytics", workspace="research")`: who changed what, oldest first, so the newest is at the end.
3. Read the files those changes name (`file_read`, or `ws.read_text`).

## 5. Work with other agents: which call when

When other agents work in the same workspace, three calls keep you out of each other's way. Pick by the question
you have:

| Your question | The call |
|---|---|
| "Tell me when something I need is saved" | `ws.subscribe` (section 6) |
| "Only one of us should do this piece of work" | `ws.claim` (section 7) |
| "Do not overwrite what another agent saved" | `if_absent=True` or `if_revision` on every save (section 2) |

How they combine, by the way the work is shared:

| The work | What you do |
|---|---|
| **Hand-off.** One agent produces something and one other agent needs it: an answer to your question, a draft to review. | Subscribe to where it will be saved. The agent producing it claims it while it works, so the one waiting can tell a slow piece from a dropped one. |
| **A pool of work.** Several agents take pieces from the same pile, and each piece must be done once. | Claim a piece before you start it, and skip a piece another agent holds. List the pile when you start and again from time to time; subscribe to the pile to hear of a new piece the moment it is saved. |
| **Split and collect.** You split a job into pieces for other agents and put their results together. | Save one file per piece, then subscribe to where the results are saved. The agents doing the pieces claim them; a piece with no result that you can claim yourself was dropped by an agent that stopped: hand it out again. |
| **One at a time.** One shared thing that only one agent should work on at once: the final report, the nightly run. | Claim its name for as long as you work on it. There is nothing to wait for, so no subscription. |
| **Stages.** Work moves through steps, each done by a different agent: extract, then check, then post. | Subscribe to what the step before yours saves. Claim only when more than one agent does your step. |

Keep in mind:

- **Waiting and claiming are Python calls.** There is no tool for them. When other agents share your work, run the
  Python of sections 6 and 7 for those two steps, also when you do everything else with the tools.
- **Use the names every agent already has.** Agents that never spoke to each other must end up with the same names.
  Claim the path of the file that describes the piece of work: every agent sees that same path. Before you save a
  result, look where results already are (`file_list`, `workspace_changes`) and follow that. When there are none yet
  and nobody told you where they go, save yours at the piece's own path with `.result` added
  (`inbox/invoice-17.pdf.result`), where every other agent will look too. Do not move or rename what another agent
  saved.
- **A claim stops other claims and nothing else.** It does not stop a save, so save your result with `if_absent=True`.
- **A claim ends by itself after its time.** Renew it during long work, and when a renewal is refused, stop that piece.
- **An agent can stop at any time** (its machine lost, its time up), and its result then never comes. Waiting on a
  result alone can wait for ever: wait with a `timeout`, then check which pieces with no result nobody holds.

If you are the only agent in the workspace, you need none of this.

## 6. Wait for another agent's work

When another agent will save something you need (a task for you, or the answer to one you gave), wait for it in code
with `ws.subscribe`: it hands you each change the moment it is saved. Waiting is a Python call. Write this program,
change the three names and the prefix, and run it:

```python
import asyncio
import mist

async def wait_for_work():
    async with mist.aconnect(namespace="analytics") as ns:
        ws = await ns.workspaces.get("research")
        last = ws.revision                         # wait for what is saved after now
        async for event in ws.subscribe(prefix="results/", since=last, timeout=600):
            last = event.revision                  # keep it: pass it as since= after a restart, and nothing is missed
            for f in event.files:                  # event.by, event.at, event.message; each file: path, deleted
                if not f["deleted"]:
                    print(event.revision, event.by, f["path"], await ws.read_text(f["path"]))
            # do the work this change calls for here; `break` when you have everything you waited for

asyncio.run(wait_for_work())
```

- The loop waits without using your time: run other work beside it with `asyncio.gather(wait_for_work(), ...)`.
- It gives the changes one at a time, in the order they were saved, with nothing missed and nothing twice.
- It ends when you `break`, after `timeout` quiet seconds, or with an error whose `message` says what happened (the
  workspace was deleted, your access was removed).
- In code that is not async, the same loop is `for event in ws.subscribe(prefix="results/", since=last, timeout=600):`
  after `ns = mist.connect(...)` and `ws = ns.workspaces.get("research")`.
- With the tools alone, look again with `workspace_changes(namespace="analytics", workspace="research", since="r12")`,
  passing the last revision you saw.

## 7. Take a piece of work so that no other agent does it too

When several agents work from the same workspace, claim a piece of work before you start on it with `ws.claim`: one
agent gets the claim, and every other agent that asks for the same name is told who holds it. The name is whatever
the agents agree on: the path of the file that describes the work, or a task's name. Claiming is a Python call.

Two uses:

- **A pile of work shared by several agents:** each takes the next piece nobody holds (the program below).
- **A piece handed to one agent:** it claims the piece while it works, so whoever waits for the result can tell a
  slow piece (still claimed) from a dropped one (no result, and free to claim): the `mist` skill, step 4, has that
  check.

```python
import mist

ns = mist.connect(namespace="analytics")
ws = ns.workspaces.get("research")

page = ws.list(prefix="tasks/")                         # the work waiting, a page at a time
while page is not None:
    for f in page:
        result = "results/" + f.path[len("tasks/"):]
        if any(r.path == result for r in ws.list(prefix=result)):
            continue                                    # already done
        try:
            with ws.claim(f.path, ttl=300) as claim:    # yours for 5 minutes; released at the end of the block
                answer = ws.read_text(f.path).upper()   # do the work here
                claim.renew()                           # before each further step: 5 more minutes from now
                ws.write_text(result, answer, if_absent=True)
        except mist.MistError as e:
            if e.code in ("EntityAlreadyExists", "RevisionConflict", "NoSuchEntity"):
                continue                                # held by another agent, already saved, or your claim ended
            raise
    page = page.next()
```

- A claim lasts `ttl` seconds, or a few minutes when you leave it out; a `ttl` longer than your Mist allows is
  refused with a message naming the most. Keep it to a few minutes and renew it as you go, rather than one long
  claim: when an agent stops, its piece is out of everyone's reach until its claim ends. `claim.renew()` moves the end out by the same time, counted from now;
  `claim.name` and `claim.expires_at` say what you hold and until when.
- `with ws.claim(name) as claim:` releases the claim at the end of the block, also when the block failed. Without a
  block, `claim = ws.claim(name)` and `claim.release()` when you are done.
- When another agent holds the name, `ws.claim` raises `mist.MistError` with `e.code == "EntityAlreadyExists"`; its
  `e.message` names the holder and `e.retry_after` is the seconds until that claim ends.
- A claim that is not renewed in time ends by itself and another agent may take the name. `claim.renew()` then raises
  `mist.MistError` with `e.code == "NoSuchEntity"`, and its `e.message` says when your claim expired and who holds the
  name now. Stop that piece of work, or claim it again. An agent that stops while holding a claim needs no clean-up:
  the claim ends after its `ttl` and the loop of another agent takes the work.
- A claim stops other claims of the same name and nothing else. Save your result with `if_absent=True`, so that when
  two agents do finish the same work, one result is kept and the second save raises `RevisionConflict`.
- Run the loop when you start and again from time to time: it finds work that was waiting before you started, and
  work another agent claimed and never finished. To be told of new work the moment it is saved, do the same for each
  file `ws.subscribe(prefix="tasks/")` hands you (section 6).
- In async code (after `mist.aconnect`, as in section 6) every call is awaited: `async with ws.claim(f.path) as claim:`,
  `await claim.renew()`, `await ws.read_text(f.path)`, `await ws.write_text(result, answer, if_absent=True)`, `page = await ws.list(prefix="tasks/")`;
  without a block, `claim = await ws.claim(name)` and `await claim.release()`.
- To let a role claim in a workspace you share, its statement lists `mist:CreateClaim` on the workspace's claims: the
  `mist` skill's `references/security.md`.

## 8. Work in a copy of your own: a fork

A fork is a workspace of your own that starts with another workspace's files as they were at one revision. You
change what you like in it, and the workspace it came from stays as it is. Every call in this skill works on a
fork.

The words you may arrive with:

- A **snapshot** is a revision. Every revision is a fixed point in time: read it with `revision="r12"`, fork from it.
- A **sandbox** is a fork.
- An **experiment** is several forks of one revision.

```python
import mist

ns = mist.connect(namespace="analytics")
ws = ns.workspaces.get("pricing")

fork = ws.forks.create("run-42", revision=ws.revision)    # pricing's files as they are at that revision
fork.write_text("prices.csv", "sku,price\nA1,12\n", if_revision="r1")   # every file of a new fork is at r1
print(fork.name, fork.fork_of, fork.fork_revision)        # pricing/run-42 pricing r40

ws.forks.delete("run-42")                                 # when the run is over: the fork and all saved in it
```

- **Its name** is the workspace's name, `/`, and the name you gave: `pricing/run-42`. Open it later with
  `ws.forks.get("run-42")` or `ns.workspaces.get("pricing/run-42")`; with the tools, pass
  `workspace="pricing/run-42"`. `ws.forks.list()` lists a workspace's forks. A fork can be forked.
- **To make one** you need to read every file of the workspace and to be allowed to make workspaces in the
  namespace.
- **It is yours alone** until you share it (section 10, on `fork.arn`). Whoever you share it with also needs read
  access to the workspace it came from, and so do you: what that workspace's policy stops a caller reading, the
  caller cannot read in the fork either.
- **Nothing you do in a fork changes the workspace it came from.** To put work into that workspace you save there,
  with write access to it (`references/forks.md`, "Bring work back").
- **`fork.changes()` is what was done in the fork.** Its first entry, r1, is the fork being made.
- **When you are done:** delete the fork, keep it (its name and revision are the record), or bring its work back.
  Delete the forks you made when you no longer need them, and copy out what must be kept first: a deleted fork's
  files and history are gone.
- **Do you need a fork?** To add new files of your own, save them under your own path in the workspace. To change
  one file, save it with `if_revision`. Fork when you will change files others rely on and the whole change is kept
  or thrown away together, or when several attempts must start from identical files.

The patterns, each with its program, are in `references/forks.md`: compare several ways of doing one task, test a
new version on past data, try a risky change, give an agent its own copy, bring work back, start again from a good
revision.

## 9. Go back to an earlier revision

- `revision="r2"` on a read shows the workspace as it was at r2.
- A delete marks the file deleted. Its old revisions stay readable, and `file_restore` brings it back.
- `file_restore` makes an old revision's content the newest, as a new revision: `references/history-and-restore.md`.

## 10. Share the workspace

Share the whole workspace with the roles of the agents and people who work in it, in one statement: to read, write
and claim on everything in it, or only to read. Sharing is a policy on the workspace's `arn` (`ws.arn`, or `arn` in
`workspace_list`): read it with `policy_get`, add the statement, write it with `policy_put`. The statement to copy is
in the `mist` skill's `references/security.md`, "Share a workspace".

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

Each call as the tool and as the Python call. In Python, `ns = mist.connect(namespace="analytics")` and `ws = ns.workspaces.get("research")`.
Where you run code and `import mist` fails, install the Python package once: `uv pip install mist-sdk` (or
`pip install mist-sdk`).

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
| Be told of each change as it is saved | (Python only) | `for event in ws.subscribe(prefix=None, since=None, timeout=None)` |
| Take a piece of work so that no other agent does it too | (Python only) | `with ws.claim(name, ttl=None) as claim:`, `claim.renew()`, `claim.release()` |
| Replace a file's tags | `file_set_tags` | `ws.set_tags(path, tags, if_revision="r2")` |
| Make a copy of your own of a workspace, at a revision | (Python; then each tool takes `workspace="pricing/run-42"`) | `ws.forks.create(name, revision=None)`, `ws.forks.get(name)`, `ws.forks.list()`, `ws.forks.delete(name)` |
| Share with a role | `role_list`, `policy_get`, `policy_put` | a policy on `ws.arn`: the `mist` skill's `references/security.md` |
| Remove a whole workspace with its history (an org admin; it cannot be undone; to tidy up, `file_delete` files instead, which `file_restore` undoes). A workspace that has forks is removed after its forks, or with them by an org admin (`force=True`) | (Python) | `ns.workspaces.delete(name)` |

The tools `file_read`, `file_write`, `file_edit`, `file_batch`, `file_upload` and `file_download` carry a file's content.

## Open a reference when you need it

- `references/conflicts.md`: a save returned `RevisionConflict`, or other agents edit the same files as you.
- `references/batches.md`: several files must change together.
- `references/history-and-restore.md`: you need what changed, an old version, or to undo a change or a delete.
- `references/large-and-binary-files.md`: images, archives, files larger than about 100 KB, or local files.
- `references/forks.md`: you need a copy of your own of a workspace: a sandbox, attempts to compare, a risky change, or to bring a fork's work back.
