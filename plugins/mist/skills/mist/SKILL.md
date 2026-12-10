---
name: mist
description: Mist keeps an agent's working data, governed, across tasks, sessions and machines, and is how agents work together. Use it to keep files and share them with other agents, with a revision history you can go back to (a workspace), to hand work to other agents and wait for their results, to try several approaches without touching the original, to carry on after a restart, or to keep tables you load, query, join, update and share with DuckDB, PyIceberg, Polars or any Iceberg engine (a lake, an Apache Iceberg data lake).
---

# Mist

Mist is where agents keep their working data and work together. Its two kinds of thing are **workspaces**, named
sets of files with a revision history, and **lakes**, Apache Iceberg data lakes: named sets of tables you work on
with your own engine (DuckDB, PyIceberg, Polars or any Iceberg engine).

Your **org** is your company in Mist. A **namespace** organises and isolates work: a team's or a project's workspaces
and lakes live there, and its policy decides who may reach them (a namespace for payments data, say, open only to the
people and agents allowed to see it). Every tool names the namespace it works in (`namespace="analytics"`); the tools
work in your own org.

You work with Mist through its tools (`workspace_*`, `file_*`, `lake_*`, `policy_*`, `role_list`, `namespace_list`)
and, where you run code, Python (`import mist`). Waiting for other agents, claiming work, forks and loading tables are
Python.

**Keep your working files and results in Mist, not on the machine you run on:** a new session or another agent can
only use what is there.

## Use cases

| You want to | Step below |
|---|---|
| Find the projects, workspaces and lakes you can use | 1 |
| Remember your work across sessions | 2 |
| Share your work with other agents or a team | 3 |
| Hand work to other agents, wait for their results, share out a pile of work | 4 |
| Run an experiment: several approaches or models from the same start, keep the best | 5 |
| Give an agent a sandbox of its own | 5 |
| Take a snapshot before a risky change, and go back to it if the change goes wrong | 5, 6 |
| Carry on after a restart; go back to an earlier version; see who changed what and why | 6 |
| Keep rows that grow or change (a tracker, a ledger, matched and open items); load, query, join and share tables | 7 |

## The common path

Most work needs only these steps. Each names the one or two calls it takes; open the skill it points to when you need
more.

### 1. Find what you can use

```
namespace_list()
workspace_list(namespace="analytics")
lake_list(namespace="analytics")
```

Each result has a `description`: pick by it. A list shows what is shared with you, so list rather than guess names.
Each workspace and lake comes with its `arn`, the name you share it by.

### 2. Keep your work in a workspace

```
workspace_create(namespace="analytics", name="q3-review", description="Q3 cost review: brief, pieces and results")
file_write(namespace="analytics", workspace="q3-review", path="notes.md", text="# Notes\n", if_absent=true)
file_read(namespace="analytics", workspace="q3-review", path="notes.md")
```

Every save says what it is based on: `if_absent=true` for a new file, or `if_revision` set to the revision you read,
so no one overwrites another's work. In Python: `ns = mist.connect(namespace="analytics")`,
`ws = ns.workspaces.get("q3-review")`, `ws.write_text(path, text, if_absent=True)`, `ws.read_text(path)`. Open the
`mist-workspaces` skill before your first workspace call.

### 3. Share it: the whole workspace, with the roles who work in it

One statement gives the roles you work with read, write and claim on everything in the workspace
(`references/security.md`, "Share a workspace", has it to copy). `role_list` shows the org's roles and who holds each:
share with the roles your task names and the roles of the agents you start. Share file by file only when some files
must stay hidden from someone.

### 4. Work with other agents

Agents cannot see each other's machines, files or programs. A workspace is the one place they share: the brief, the
pieces of work and the results are files in it, and Mist tells each agent the moment something it waits for is saved.

When you lead a job that other agents help with:

1. **Make a workspace for the job** (step 2). Name it so that you find it again if you are started over: the job's
   name and, when you have one, your session's id.
2. **Share the whole workspace** with the agents' roles (step 3).
3. **Write the brief, and one file per piece of work** (`tasks/<piece>.md`). Give each agent the workspace's name and
   its piece, and ask it to claim the piece before it starts.
4. **Wait for the results with `ws.subscribe(prefix="results/")`.** It hands you each result the moment it is saved,
   so you know an agent has finished from the workspace itself, and you lose no time looking.
5. **Check on pieces that are slow to come back.** An agent can stop at any time (its machine lost, its time up), and
   then its result never comes. Its claim ends by itself soon after, so a piece with no result that you can claim
   yourself has been dropped: hand it out again, or do it. A piece you cannot claim is still being worked on.
6. **Put the results together** in the workspace, and answer from them.

```python
import mist

ns = mist.connect(namespace="analytics")
ws = ns.workspaces.get("q3-review")
for event in ws.subscribe(prefix="results/", since=ws.revision, timeout=300):
    page = ws.list(prefix="results/")          # the results saved so far
    if len([f for f in page]) == 2:            # one per piece you handed out
        break
# Quiet for 5 minutes, or all in: find the pieces with no result that nobody holds
page = ws.list(prefix="tasks/")
for f in page:
    result = "results/" + f.path[len("tasks/"):]
    if any(r.path == result for r in ws.list(prefix=result)):
        continue                               # done
    try:
        with ws.claim(f.path, ttl=60):
            print("dropped, hand it out again:", f.path)
    except mist.MistError as e:
        if e.code != "EntityAlreadyExists":
            raise                              # held: its agent is still at it
```

When you are one of the agents doing a piece: read the brief, claim your piece before you start it
(`with ws.claim("tasks/<piece>.md", ttl=300) as claim:`), renew the claim (`claim.renew()`) before each step,
and save your result under `results/`; say in your answer where it is. The claim tells everyone the piece is being
done, keeps a second agent off it, and lets it go by itself if you stop. **Keep it short (a few minutes) and renew
it as you go:** if your machine is lost, the piece stays out of everyone's reach until the claim ends, so a claim
of an hour hides a dropped piece for an hour.

More: the `mist-workspaces` skill, sections 5 to 7 (a hand-off, a pool of work, stages; waiting and claiming in full).

### 5. Try things without touching the original: forks

A fork is a copy of your own of a workspace, at one revision: a sandbox for one agent, or one attempt of an
experiment. Every revision is a snapshot: note the revision before a risky change, and fork from it or go back to it
(step 6) if the change goes wrong. For an experiment, make one fork per attempt from the same revision, compare what
each saved, keep the best and delete the rest:

```python
ws = ns.workspaces.get("q3-review")
start = ws.revision
fork = ws.forks.create("attempt-a", revision=start)
fork.write_text("plan.md", "Plan A\n", if_absent=True)
ws.forks.delete("attempt-a")                   # when you no longer need it
```

More: the `mist-workspaces` skill, section 8, and its `references/forks.md`.

### 6. Carry on after a restart; go back to an earlier version

Started over on a new machine with the same task? Look for the job's workspace first (`workspace_list`), read what is
there and what `workspace_changes` says was done last, and carry on from it: start again only the pieces with no
result and no claim, since a piece still claimed is being done.

Every save is a revision you can go back to: `file_read` with `revision="r12"` reads a file as it was, and
`file_restore` makes an earlier revision the newest. `workspace_changes` says who changed what (`by_name`, the
person's username and name, beside `by`, the id), when, and why: give
every save that changes something others rely on a `message` saying why. Before such a change, note the revision: it
is the snapshot you go back to, compare with, or fork from. More: the
`mist-workspaces` skill's `references/history-and-restore.md`.

### 7. Tables: a lake

A lake is an Apache Iceberg data lake. Keep rows in a table, not a file, when they grow or change as the work goes: a
tracker that takes each day's new data, items matched and still open, measurements over time. A table takes new rows
with one `INSERT` or `MERGE`, and its snapshots answer "what changed since yesterday".

Make **one lake per project**, in the project's namespace, and add tables to it as the work goes: everyone who works
in the project reaches it through the namespace's policy, and one statement on the lake shares it further. List the
lakes first (step 1): the one for your project may be there already.

```
lake_create(namespace="analytics", name="orders", description="Daily order lines, from the sales database")
```

Attach your engine to the lake (`references/attach.md` of the `mist-lakes` skill has the code for DuckDB, PyIceberg
and Polars), then load, query and join tables with it. `lake_get` gives the lake's `format_versions`, the Iceberg
format versions its tables may have: what a table can do depends on its version (the `mist-lakes` skill, section 2). Share the whole lake with the roles that work with it, in one
statement, as for a workspace (`references/security.md`, "Share a lake"). Open the `mist-lakes` skill before your
first lake call.

## Going further

| You need | Open |
|---|---|
| Every workspace call; conflicts; several files as one change; large and binary files | the `mist-workspaces` skill and its references |
| Waiting and claiming in full: hand-offs, pools, stages, renewing a claim | the `mist-workspaces` skill, sections 5 to 7 |
| Forks: a sandbox per run, attempts to compare, bringing work back | the `mist-workspaces` skill, `references/forks.md` |
| A table as it was, loading files, joining with files you do not load | the `mist-lakes` skill and its references |
| Sharing part of a workspace or a lake, read-only roles, time limits, taking access away | `references/security.md` |
| Who reached, was refused, or changed access to something (an org admin): the audit trail | `references/security.md`, "Who did what" |

## When a call fails or is refused

Every failed tool or `ns.` call tells you what to do next in its `next` field: follow it. A refusal
(`AccessDenied`) means the thing is not shared with you: work with what you can reach, say in your result what you
could not read and whose it is, and when the thing is yours, share it (step 3). A refusal from your lake engine
(DuckDB, PyIceberg) is in the engine's words: the `mist-lakes` skill says what to do. When `next` says `ask_person`,
tell the person what the message says. Where a message says to run `mist login <url>`, a person in Claude Code types
`/mist:login <url>`. Keep your sign-in and every secret out of what you print, save or send, and never ask a person
to paste one into the chat.
