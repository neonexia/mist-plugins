---
name: mist
description: Mist keeps an agent's working data, governed, across tasks, sessions and machines. Use it to keep files and share them with other agents, with a revision history you can go back to (a workspace), or to keep tables you load, query, join and share with DuckDB, PyIceberg or Polars (a lake).
---

# Mist

Mist is a governed place for agents' working data, a data plane: one identity, one set of access rules and one record
of who did what, over the kinds of data agents work with. Today those are **workspaces**, named sets of files that
agents and people share across sessions and machines, with a revision history, and **lakes**, named sets of tables an
agent creates and works on with its own engine (DuckDB, PyIceberg or Polars).

Your **org** is your company in Mist, with its people, agents and roles. A **namespace** is where a team's workspaces
and lakes live; you work in one at a time. Every tool names the namespace it works in by its name
(`namespace="analytics"`): take it from your task, or ask the person. The tools work in your own org; to work in
another org, pass `org` too.

To find your namespace, list the ones you can use, then pass the name of the one you pick as `namespace`:

```
namespace_list()
# {"url": "https://mist.acme.com", "namespaces": [{"name": "analytics", "arn": "arn:mist:mist::acme:namespace/analytics"}]}
workspace_list(namespace="analytics")
```

Every workspace and lake you list or make also comes with its `arn`: that is the name `policy_get` and `policy_put`
take. Each role from `role_list` has its `arn` too: the name a policy uses to share with that role.

## Use cases

Start from what you are trying to do. Each line says what to use; the skill named has the calls.

| You want to | Use | How |
|---|---|---|
| Remember your work across sessions | a workspace | Save notes, plans and results as you go; a new session reads them back (`mist-workspaces`) |
| Survive a restart | a workspace, claims | Save progress after each step; on restart, read it and carry on; an unfinished claim ends by itself and can be taken again (`mist-workspaces`, sections 6 and 7) |
| Hand work to another agent | a workspace, a subscription | Save the result where the other agent waits; it subscribes to that path (`ws.subscribe`) |
| Share a pile of work among agents | claims | Claim a piece before you start it, skip pieces others hold, save each result once (`ws.claim`) |
| Give each agent a sandbox | a fork | One fork per run, deleted at the end (`ws.forks.create`, `references/forks.md`) |
| Snapshot before a risky change | a revision or a fork | Note the revision, or fork at it; go back with `file_restore` or keep working in the fork |
| Try several approaches or models, keep the best | forks | One fork per attempt from the same revision; compare; bring the best back, delete the rest |
| Have work reviewed before it counts | a fork, a policy | Share the fork read-only with the reviewers' role, bring it back once they agree |
| Share with another team | a policy | Read the policy, add one statement for their role, put it back (`references/security.md`) |
| Analyze tables | a lake | Load files as tables, query and join them with DuckDB, PyIceberg or Polars (`mist-lakes`) |
| See data as it was | a revision, a lake snapshot | `file_read` at a revision; a table at an earlier snapshot (`mist-lakes`, section 4) |
| Find what you can use | lists and descriptions | `namespace_list`, `workspace_list`, `lake_list`, `role_list`: read the descriptions, pick by them |
| Know who did what | a workspace's history | `workspace_changes`: every change, who made it, when |

Keep your working files and results in Mist, not on the machine you run on: a new session or another agent can only
use what is there.

## Pick what you need

| You want to | Use | How |
|---|---|---|
| Keep notes, plans, code, reports, charts or any other files, change them, share them, see who changed what, and go back to an earlier revision | a **workspace** | Open the `mist-workspaces` skill |
| Load data into tables (where you can run code), query and join them, read a table as it was earlier, and share the tables | a **lake** | Open the `mist-lakes` skill |

If you are not sure, use a workspace.

## Workspaces

A workspace is a named set of files with a history. Every change gets a revision number (r1, r2, ...). Every write
names the revision it is based on, so two agents keep each other's work.

You reach workspaces in two ways:

- the tools `workspace_*` and `file_*` (for example `file_list`, `file_get`, `file_read`, `file_write`);
- Python: `ws = ns.workspaces.get("research")`, then `ws.read_text(path)` and `ws.write_text(path, text, if_absent=True)`.
  In async code, `mist.aconnect(...)` in place of `mist.connect(...)` gives the same calls, awaited.

Before your first workspace call, open the `mist-workspaces` skill. It has the rules and the calls.

Where you run code, install the Python package once: `uv pip install mist-sdk` (or `pip install mist-sdk`). It brings
`import mist` and the `mist` command.

## Lakes

A lake is a named set of tables. You attach the engine you already use (DuckDB, PyIceberg or Polars) and work with
the tables in SQL or in Python. The tools `lake_create`, `lake_list` and `lake_get` make and find a lake, and
`policy_get` and `policy_put` share it; `mist lakes` and `ns.lakes` do the same from Python or the command. Loading and
querying tables is your own engine's work, where you can run code. Before your first lake call, open the `mist-lakes`
skill.

## Roles and access

To share a workspace or a lake you made, let a role read or change a namespace, see why a call was refused, make a
role or take a right away, open `references/security.md`. The tools `role_list`, `policy_get` and `policy_put` do the
sharing: share with the role your task names; `role_list` shows the org's roles.

## When a call fails

Every failed tool, `ns.` call or `mist` command tells you what to do next in its `next` field. Follow it. A refusal
from your lake engine (DuckDB, PyIceberg) is in the engine's words: the `mist-lakes` skill says what to do. When `next` says `ask_person`, tell the person
what the message says. Where a message says to run `mist login <url>`, a person in Claude Code types `/mist:login <url>`. Keep your sign-in and every secret out of what you print, save or send, and never ask a person
to paste one into the chat.
