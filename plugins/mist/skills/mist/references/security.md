# Roles and access in Mist

Open this to make a role, to let a role read or change a namespace, a workspace or a lake, to find out why a call was
refused, or to take a right away.

## The model

- **Who you are** comes from your company's identity provider. `mist whoami` (Python: `ns.whoami()`) shows your name
  in Mist, such as `arn:mist:mist::acme:agent/corp/agent-7`, and the roles you hold.
- **A role** belongs to your org and is held through a group: everyone in the group holds the role.
- **A policy** on a thing (a namespace, a workspace, a lake) says which roles may do what to it. It is a JSON document
  of statements, as in AWS IAM.
- **Every action** is recorded under the name of whoever did it.

Roles and policies are set up once, by whoever runs access for the team: an org admin makes the roles and the
namespaces; whoever may change a thing's policy shares it (the agent that made a workspace or a lake may change
its policy).

With the tools, `role_list` lists the org's roles, and `policy_get` and `policy_put` read and change a thing's
policy. Roles are made and changed from Python (`ns = mist.connect(namespace="analytics")`) or with the `mist` command.

## Make a role and tie it to a group

An org admin makes a role from a group of the company's identity provider. The group is
`issuer=<alias>,claim=<claim>,value=<group>`: the alias your org gave its identity provider, the field of the sign-in
that lists groups (usually `groups`; Amazon Cognito's is `cognito:groups`), and the group's name.

```bash
mist roles put --org acme reviewers --group issuer=corp,claim=groups,value=reviewers
mist roles list --org acme
mist roles get --org acme reviewers
```

```python
ns.client.roles.put("reviewers", groups=[{"issuer": "corp", "claim": "groups", "value": "reviewers"}])
ns.client.roles.list()
ns.client.roles.get("reviewers")
```

`put` replaces the whole role: to add a group, read the role, and put it back with all its groups (`--group` once for
each). A role is usable within a few seconds.

## Let a role read or change a thing

The same steps for a namespace, a workspace and a lake: read the thing's policy, add one statement for the role, and
put the whole document back with the version you read. Every other statement, your own included, stays. Share with
the role your task names: `role_list` lists the org's roles, and a role's `arn`, `arn:mist:mist::<org>:role/<name>`,
goes into its `Principal`.

To share only some files of a workspace, say one report among many, grant reading those files' paths and listing
the workspace itself: whoever lists it then sees only the files they may read, so the one you shared is easy to find.

The thing's name (its ARN) is the `arn` field of `mist workspaces get <name>`, `mist lakes get <name>` and
`mist namespaces get <name>`; in Python, `ws.arn`, `lake.arn` and `ns.arn`.

With the tools, the steps are the same. The thing's `arn` is in what lists or makes it: `namespace_list`,
`workspace_list` and `workspace_create`, `lake_list`, `lake_get` and `lake_create`; a workspace's is
`arn:mist:mist::<org>:namespace/<namespace>/workspace/<name>`. `role_list` shows each role's `arn`. Put the whole
document back: in place of each `<...>` below, the statements you read, then the new one.

```
role_list()
policy_get(arn="arn:mist:mist::acme:namespace/team/workspace/research")
```

```json
{"policy": {"Version": "2012-10-17", "Statement": ["<every statement of the policy>"]}, "version": "3"}
```

```
policy_put(arn="arn:mist:mist::acme:namespace/team/workspace/research", document={"Version": "2012-10-17", "Statement": ["<every statement you read>", {"Sid": "reviewers", "Effect": "Allow", "Principal": {"Mist": "arn:mist:mist::acme:role/reviewers"}, "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile"], "Resource": ["arn:mist:mist::acme:namespace/team/workspace/research", "arn:mist:mist::acme:namespace/team/workspace/research/file/*"]}]}, if_match="3")
```

The result is the stored `policy` and its new `version`. `PreconditionFailed` (`next: reread_and_redo`) means
someone changed the policy since your `policy_get`: read it again and redo your change.

In Python, the same for the workspace `research`. Copy it as it is:

```python
ws = ns.workspaces.get("research")
reviewers = {"Sid": "reviewers", "Effect": "Allow",
             "Principal": {"Mist": f"arn:mist:mist::{ns.client.org_name}:role/reviewers"},
             "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile"],
             "Resource": [ws.arn, ws.arn + "/file/*"]}
policy, version = ns.client.policies.get(ws.arn)
# keep every statement, your own included; replace an older one for reviewers
policy["Statement"] = [st for st in policy["Statement"] if {"Sid": None, **st}["Sid"] != "reviewers"] + [reviewers]
stored, version = ns.client.policies.put(ws.arn, policy, if_match=version)
```

The same on the command line, with `jq`, in the org `acme` and the namespace `team`:

```bash
ARN=arn:mist:mist::acme:namespace/team/workspace/research
mist policies get --org acme $ARN > policy.json 2> version.txt
jq --arg arn "$ARN" '.Statement |= map(select(.Sid != "reviewers")) + [{"Sid": "reviewers", "Effect": "Allow", "Principal": {"Mist": "arn:mist:mist::acme:role/reviewers"}, "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile"], "Resource": [$arn, ($arn + "/file/*")]}]' policy.json > new.json
mist policies put --org acme $ARN file://new.json --if-match "$(sed -n 's/^version: //p' version.txt)"
```

`mist policies get` prints the document on stdout and `version: <n>` on stderr. The put returns the policy as it is
now stored; when it holds the role's statement, the role has the access, within a few seconds. If someone changed
the policy since you read it, the put is refused with `PreconditionFailed` (`next: reread_and_redo`): read
it again and redo your change.

For a lake, the statement names the lake and the tables it gives. A table's name is
`<lake arn>/table/<schema>/<table>`:

```python
lake = ns.lakes.get("orders")
reviewers = {"Sid": "reviewers", "Effect": "Allow",
             "Principal": {"Mist": f"arn:mist:mist::{ns.client.org_name}:role/reviewers"},
             "Action": ["mist:GetLake", "mist:GetTableData"],
             "Resource": [lake.arn, f"{lake.arn}/table/*"]}     # every table of the lake
```

Give less by naming less: `f"{lake.arn}/table/sales/*"` is every table of schema `sales`, and
`f"{lake.arn}/table/sales/daily"` is that one table. Write schema and table names in lowercase, whatever case the
engine shows them in. Whoever may read a table attaches to the lake and sees that
table's schema and that table; the other tables are not listed for them and a read of one is refused. To let a role
write, add `mist:PutTableData` on the same names: on tables it makes, changes and drops them; on the lake itself
(`lake.arn`) it makes and drops schemas.

For a namespace, `Resource` is the namespace's ARN, and may also name everything in it (`<namespace arn>/*`). An org
admin gives a namespace its first policy when making it, and may name roles whose holders may do everything in it:

```bash
mist namespaces create --org acme team --policy file://team-policy.json --admin-role team-leads
```

### A statement

```python
{"Sid": "reviewers",                  # a name for the statement: letters, digits, hyphens; unique in the policy
 "Effect": "Allow",                   # or "Deny"; a Deny wins over every Allow
 "Principal": {"Mist": "arn:mist:mist::acme:role/reviewers"},  # a role; in Python or the command also one agent: its name from mist whoami
 "Action": ["mist:GetWorkspace", "mist:ListFiles", "mist:GetFile"],
 "Resource": ["arn:mist:mist::acme:namespace/team/workspace/research",
              "arn:mist:mist::acme:namespace/team/workspace/research/file/*"]}
```

- `Resource` is the thing or something in it. In a workspace, `.../file/*` is every file and `.../file/drafts/*` one
  folder; `.../claim/*` is every name an agent may claim (`ws.claim`) and `.../claim/tasks/*` the names under
  `tasks/`. `*` matches any characters.
- `Condition` limits a statement in time: `{"DateLessThan": {"mist:CurrentTime": "2026-12-31T00:00:00Z"}}`, or
  `DateGreaterThan`.
- Name each action you grant. Making and deleting namespaces and deleting workspaces are an org admin's alone: an
  `Allow` that names them, or a pattern such as `mist:*` that matches them, is refused with `MalformedPolicy`.

The actions most used:

| Thing | Read | Change |
|---|---|---|
| workspace | `mist:GetWorkspace` and `mist:ListFiles` on the workspace, `mist:GetFile` on its files (`<workspace arn>/file/...`) | add `mist:PutFile`, `mist:DeleteFile` on its files; `mist:CreateClaim` on `<workspace arn>/claim/...` to claim work in it |
| lake and its tables (`<lake arn>/table/...`) | `mist:GetLake` on the lake, `mist:GetTableData` on the tables | add `mist:PutTableData` on the tables; on the lake too, to make and drop schemas |
| namespace | `mist:GetNamespace`, `mist:ListWorkspaces`, `mist:ListLakes` | add `mist:CreateWorkspace`, `mist:CreateLake` |
| any of them | `mist:GetResourcePolicy` | `mist:PutResourcePolicy`: may share it further |

Every action, the things it applies to and the condition keys are in `mist reference` (Python:
`ns.client.reference()`). Its `Name`s are written there without `mist:`; write them with it in a policy.

## See who may do what, and why a call was refused

A refused call is `AccessDenied` (403), with `next: ask_person`. Its `rule` says why:

| `rule` | Meaning |
|---|---|
| `no-statement-allows` | no statement allows this action for you on this thing |
| `explicit-deny` | a `Deny` statement refuses it; the message names it |
| `org-admin-required` | only an org admin may do this |

The error also has `message` and `request_id`; in Python it is `mist.PermissionDeniedError` with `code`, `rule`,
`message`, `request_id` and `next`. A lake engine
reports it as `Forbidden` (DuckDB) or `AccessDenied` (PyIceberg).

Simulate asks whether an action would be allowed, and which statement decides. It needs the right to simulate (an
org admin has it):

```bash
mist policies simulate --org acme --action mist:GetFile --resource arn:mist:mist::acme:namespace/team/workspace/research/file/notes.md --role reviewers
```

```python
ns.client.policies.simulate("mist:GetFile", ws.arn + "/file/notes.md", roles=["reviewers"])
```

The answer's `decision` is `allow`, `explicit_deny` or `implicit_deny` (no statement allows it); `by` names the
statement that decided (`policy`: `resource`, `namespace` or `role/<name>`; `sid`; `index`); `admin` is true when an
admin's rights allowed it. Without `--role` the roles are yours. The question is asked as you, so a statement that
names you (such as your `creator` statement) still counts: read `by`, or name a member of the role with
`--principal <agent arn>`.

## Take a right away; delete a role

Read the policy, write it back without the role's statement, with the version you read (as above, with
`map(select(.Sid != "reviewers"))` and nothing added). `mist policies delete <arn>` (Python:
`ns.client.policies.delete(arn)`) removes every statement, yours included: afterwards only admins may use the thing.
A policy you put keeps at least one statement; to remove the last one, use `delete`.

```bash
mist roles delete --org acme reviewers
```

```python
ns.client.roles.delete("reviewers")
```

A role that a policy or a namespace's admin roles still name is not deleted (`DeleteConflict`, rule `role-in-use`,
naming where): take it out of those first.

## What an agent does at run time

- Work with the identity it was started with. It needs no role call to do its work.
- When it shares what it made, it shares with the role its task names, with the steps above.
- When a call fails, it follows the error's `next`: on `ask_person`, it tells the person which action on which thing
  was refused, and the message.
