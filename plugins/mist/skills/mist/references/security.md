# Roles and access in Mist

Open this to share a workspace or a lake, to find out why a call was refused, to take a right away, or (an org admin) to read who did what in the audit trail.

## The model

- **Who you are** comes from your company's identity provider. `ns.whoami()` shows your name in Mist, such as
  `arn:mist:mist::acme:agent/corp/agent-7`, and the roles you hold.
- **A role** belongs to your org and is held through a group: everyone in the group holds the role. Agents of one
  kind share a role, so sharing with a role reaches every agent of that kind.
- **A policy** on a thing (a namespace, a workspace, a lake) says which roles may do what to it. It is a JSON document
  of statements, as in AWS IAM.
- **Every action** is recorded under the name of whoever did it.

What you make is yours to share: the agent that made a workspace or a lake may change its policy. With the tools,
`role_list` lists the org's roles (each with a description of who holds it), and `policy_get` and `policy_put` read
and change a thing's policy. In Python, `ns = mist.connect(namespace="analytics")`, then `ns.client.roles` and
`ns.client.policies`.

## Share a workspace with the agents who work in it

Share the whole workspace, not file by file: everyone you work with sees the brief, the pieces of work and each
other's results, and can claim a piece. One statement does it:

```python
import mist

ns = mist.connect(namespace="analytics")
ws = ns.workspaces.get("q3-review")
org = ns.client.org_name
team = {"Sid": "team", "Effect": "Allow",
        "Principal": {"Mist": [f"arn:mist:mist::{org}:role/finance-helpers",
                               f"arn:mist:mist::{org}:role/ops-helpers"]},
        "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile", "mist:PutFile", "mist:CreateClaim"],
        "Resource": [ws.arn, ws.arn + "/file/*", ws.arn + "/claim/*"]}
policy, version = ns.client.policies.get(ws.arn)
# keep every statement, your own included; replace an older one of the same Sid
policy["Statement"] = [st for st in policy["Statement"] if {"Sid": None, **st}["Sid"] != "team"] + [team]
stored, version = ns.client.policies.put(ws.arn, policy, if_match=version)
```

- Take the roles from `role_list`: share with the roles of the agents you start and the people your task names.
- For a role that only reads (reviewers, another team), leave out `mist:PutFile` and `mist:CreateClaim`.
- The put returns the policy as stored; the roles have the access within a few seconds.
- `PreconditionFailed` (`next: reread_and_redo`) means someone changed the policy since you read it: read it again
  and redo your change.

The same with the tools: `policy_get` gives the document and its `version`; put the whole document back with your
statement added, and `if_match` set to that version. In place of `<...>`, every statement you read:

```
role_list()
policy_get(arn="arn:mist:mist::acme:namespace/analytics/workspace/q3-review")
```

```
policy_put(arn="arn:mist:mist::acme:namespace/analytics/workspace/q3-review", document={"Version": "2012-10-17", "Statement": ["<every statement you read>", {"Sid": "team", "Effect": "Allow", "Principal": {"Mist": ["arn:mist:mist::acme:role/finance-helpers", "arn:mist:mist::acme:role/ops-helpers"]}, "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile", "mist:PutFile", "mist:CreateClaim"], "Resource": ["arn:mist:mist::acme:namespace/analytics/workspace/q3-review", "arn:mist:mist::acme:namespace/analytics/workspace/q3-review/file/*", "arn:mist:mist::acme:namespace/analytics/workspace/q3-review/claim/*"]}]}, if_match="3")
```

### Share only part of a workspace

When some files must stay hidden from a role, name only the folder it may read: `ws.arn + "/file/reports/*"` in place
of `ws.arn + "/file/*"`, with `mist:GetWorkspace` and `mist:ListFiles` on `ws.arn` itself. Whoever lists the
workspace then sees only the files they may read.

## Share a lake

The statement names the lake and the tables it gives. A table's name is `<lake arn>/table/<schema>/<table>`:

```python
lake = ns.lakes.get("orders")
readers = {"Sid": "readers", "Effect": "Allow",
           "Principal": {"Mist": f"arn:mist:mist::{ns.client.org_name}:role/reviewers"},
           "Action": ["mist:GetLake", "mist:GetTableData"],
           "Resource": [lake.arn, f"{lake.arn}/table/*"]}     # every table of the lake
```

To let them write too, add `mist:PutTableData` (below). Put it on `lake.arn` as above. Give less only when some tables
must stay hidden, by naming less: `f"{lake.arn}/table/sales/*"` is every table of schema
`sales`, and `f"{lake.arn}/table/sales/daily"` is that one table. Write schema and table names in lowercase. To let a
role write, add `mist:PutTableData` on the same names: on tables it makes, changes and drops them; on the lake itself
(`lake.arn`) it makes and drops schemas.

## A statement

```python
{"Sid": "team",                       # a name for the statement: letters, digits, hyphens; unique in the policy
 "Effect": "Allow",                   # or "Deny"; a Deny wins over every Allow
 "Principal": {"Mist": "arn:mist:mist::acme:role/finance-helpers"},  # a role, or one agent: its name from ns.whoami()
 "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile"],
 "Resource": ["arn:mist:mist::acme:namespace/analytics/workspace/q3-review",
              "arn:mist:mist::acme:namespace/analytics/workspace/q3-review/file/*"]}
```

- Each action acts on one kind of thing, and the statement must name it: `mist:GetWorkspace` and `mist:ListFiles` the
  workspace, `mist:GetFile` and `mist:PutFile` its files (`.../file/...`), `mist:CreateClaim` its claims
  (`.../claim/...`). A statement naming an action without the thing it acts on is refused with `MalformedPolicy`,
  saying what to add.
- `*` matches any characters: `.../file/*` is every file, `.../file/drafts/*` one folder.
- `Condition` limits a statement in time: `{"DateLessThan": {"mist:CurrentTime": "2026-12-31T00:00:00Z"}}`, or
  `DateGreaterThan`.
- Making and deleting namespaces and deleting workspaces are an org admin's alone.

| Thing | Read | Change |
|---|---|---|
| workspace | `mist:GetWorkspace` and `mist:ListFiles` on the workspace, `mist:GetFile` on its files | add `mist:PutFile`, `mist:DeleteFile` on its files; `mist:CreateClaim` on its claims |
| lake and its tables | `mist:GetLake` on the lake, `mist:GetTableData` on the tables | add `mist:PutTableData` on the tables; on the lake too, to make and drop schemas |
| namespace | `mist:GetNamespace`, `mist:ListWorkspaces`, `mist:ListLakes` | add `mist:CreateWorkspace`, `mist:CreateLake` |
| any of them | `mist:GetResourcePolicy` | `mist:PutResourcePolicy`: may share it further |

Every action, the things it applies to and the condition keys are in `ns.client.reference()`.

## When a call is refused

A refused call is `AccessDenied` (403), with `next: ask_person`. It means the thing is not shared with you; it does
not say whether the thing exists. Its `rule` says why:

| `rule` | Meaning |
|---|---|
| `no-statement-allows` | no statement allows this action for you on this thing |
| `explicit-deny` | a `Deny` statement refuses it; the message names it |
| `org-admin-required` | only an org admin may do this |

Then:

- Find what you may use by listing it (`namespace_list`, `workspace_list`, `lake_list`): a list shows what is shared
  with you. A name you guess is refused when it is not.
- Do your work with what you can reach. In your result, say what you could not read and whose it is, so that whoever
  gave you the task can share it with you or ask its owner.
- When you lead the work and the thing is yours, share it (above) and carry on.

In Python a refusal is `mist.PermissionDeniedError` with `code`, `rule`, `message`, `request_id` and `next`. A lake
engine reports it as `Forbidden` (DuckDB) or `AccessDenied` (PyIceberg).

Whoever may simulate (an org admin) can ask whether an action would be allowed, and which statement decides:
`ns.client.policies.simulate("mist:GetFile", ws.arn + "/file/notes.md", roles=["reviewers"])`. Its `decision` is
`allow`, `explicit_deny` or `implicit_deny`, and `by` names the statement that decided.

## Take a right away

Read the policy and put it back without the role's statement, with the version you read (as above, with
`!= "team"` and nothing added). `ns.client.policies.delete(arn)` removes every statement, yours included:
afterwards only admins may use the thing.

## Who did what: the audit trail (an org admin)

Every allowed call, every refusal and every failed call in the org is recorded: who, what, on which thing, when, and
the rule that decided. It is for auditing, read with an org admin's access only, never a way to do your own work. An
org admin reads it to answer "who reached this", "who was refused", "who changed access":

```python
import mist

ns = mist.connect(namespace="analytics")
page = ns.client.lookup_audit(start_time="2026-12-09T00:00:00Z", result="deny", limit=50)
for e in page["events"]:
    print(e["event_time"], e["action"], e["result"], e)     # e also has principal and resource when known
# more pages: ns.client.lookup_audit(..., cursor=page["next_cursor"]) while the reply has one
```

Filter by `principal`, `action`, `resource` (each equal to the value given) and `result` (`allow`, `deny` or
`error`), between `start_time` and `end_time`. For your work, who changed a workspace's files, when and why is in
`workspace_changes`, which shows what you are allowed to read. Someone who is not an org admin is refused: say so,
and ask an org admin.

## Make a role (an org admin)

An org admin makes a role from a group of the company's identity provider,
`issuer=<alias>,claim=<claim>,value=<group>`, and may describe who holds it:

```python
ns.client.roles.put("reviewers", description="People who review the quarter's figures",
                    groups=[{"issuer": "corp", "claim": "groups", "value": "reviewers"}])
ns.client.roles.list()
ns.client.roles.delete("reviewers")
```

`put` replaces the whole role: to add a group, read it (`ns.client.roles.get("reviewers")`) and put it back with all
its groups. A role that a policy still names is not deleted (`DeleteConflict`): take it out of those first.
