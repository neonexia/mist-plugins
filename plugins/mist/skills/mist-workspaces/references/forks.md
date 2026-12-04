# Forks

Open this when you need a copy of your own of a workspace: a sandbox for one run, several attempts to compare, a
risky change to try first, or to bring a fork's work back.

A fork starts with a workspace's files as they were at one revision. Saves in the fork stay in the fork. In every
program below, `ns = mist.connect(org="acme", namespace="analytics")` and `ws = ns.workspaces.get("pricing")`.

| You want to | Do this | It ends with |
|---|---|---|
| Give an agent its own copy to work in | One fork for the run | The fork deleted when the run ends |
| Compare several ways of doing one task | One fork per way, all from the same revision | The same file read from each fork; all but the best deleted |
| Test a new version of an agent on past data | A fork at the past revision | Its output compared with what the workspace held later; the fork deleted |
| Try a risky change to files others rely on | A fork, the change made there, the result checked | The fork deleted, or its work brought back |
| Improve the best attempt | A fork of the winning fork | The new fork kept or deleted |
| Start again from a good revision after a bad change | A fork at the last good revision | The agent works on in the fork |

## The rules that make these work

1. **Same start.** Read the workspace's revision once and pass it as `revision=` to every fork. Forks made a moment
   apart without it can start from different revisions, and comparing them then tells you nothing.
2. **Same place for results.** Every attempt saves its result at the same path, so comparing is one read per fork.
3. **Write down the revision.** Save the revision a run started from with its result, so the run can be made again
   from the same files. Before a risky step in a workspace itself (a bulk change, a new version of an agent), note
   its revision first: that is the point to fork from if the step goes wrong.
4. **Another agent in your fork.** A fork is yours alone until you share it: add a statement to the policy on
   `fork.arn`, as for any workspace. The other agent also needs read access to the workspace the fork came from.
5. **Clean up.** Delete the forks you made when the work is done. A deleted fork's files and history are gone, so
   copy out what must be kept (a score, a log) first.
6. **When a fork is the wrong tool.** New files of your own: save them under your own path in the workspace. One
   file to change: save it with `if_revision`.

## A copy for one run

```python
fork = ws.forks.create("run-42")                    # the workspace's newest files
try:
    text = fork.read_text("prices.csv")
    fork.write_text("prices.csv", text.replace("12", "13"), if_revision="r1")
    fork.write_text("results/summary.md", "one price changed\n", if_absent=True)
finally:
    ws.forks.delete("run-42")
```

With the tools, an agent works in the fork by its full name: `file_read(org="acme", namespace="analytics",
workspace="pricing/run-42", path="prices.csv")`.

## Several attempts, one kept

```python
start = ws.revision                                  # every attempt starts from the same revision
for name in ["try-a", "try-b", "try-c"]:
    ws.forks.create(name, revision=start)

# each attempt's agent works in its own fork and saves results/score.txt there

for name in ["try-a", "try-b", "try-c"]:
    fork = ws.forks.get(name)
    print(name, fork.read_text("results/score.txt"))  # the same file from each fork: compare them

for name in ["try-a", "try-c"]:                      # try-b was best
    ws.forks.delete(name)                            # the best one stays: its name and revision are the record
```

To improve the best attempt, fork it: open it with `ns.workspaces.get("pricing/try-b")` and make a fork of that.

## A new version on past data

```python
fork = ws.forks.create("check-v2", revision="r40")   # the files as they were at r40
# the new version of the agent runs in the fork and saves results/report.md
new = fork.read_text("results/report.md")
old = ws.read_text("results/report.md", revision="r55")   # what the workspace held after the earlier run
print(new == old)
ws.forks.delete("check-v2")
```

To find the revision to fork from, read the workspace's history: `ws.changes()` gives each change's `revision`,
`at` and `by`.

## Bring work back

A fork's work goes into the workspace it came from as an ordinary save there, so you need write access to that
workspace. Save every file the fork changed in one batch, each based on the file's revision when the fork was made.
If another agent changed one of those files in the workspace since, nothing is saved and the error names each file
with its revision now. Read each from the workspace, redo your change on it in the fork, put its revision in
`seen`, and run this again.

```python
fork = ws.forks.get("run-42")

changed = {}                                         # what was done in the fork: the last change to a path wins
page = fork.changes(since="r1")
while page is not None:
    for change in page:
        for f in change.files:
            changed[f["path"]] = f["deleted"]
    page = page.next()

before = {}                                          # each file's revision in the workspace when the fork was made
page = ws.list(revision=fork.fork_revision)
while page is not None:
    for f in page:
        before[f.path] = f.revision
    page = page.next()

seen = {}                                            # after a conflict: {"prices.csv": "r44"}, files you looked at again
for path in seen:
    before[path] = seen[path]

batch = ws.batch(message="from the fork run-42")
for path in changed:
    deleted = changed[path]
    if deleted and path in before:
        batch.delete_file(path, if_revision=before[path])
    elif not deleted and path in before:
        batch.write_bytes(path, fork.read_bytes(path), if_revision=before[path])
    elif not deleted:
        batch.write_bytes(path, fork.read_bytes(path), if_absent=True)
try:
    batch.save()                                     # all of it as one revision, or none of it
except mist.MistError as e:
    if e.code != "RevisionConflict":
        raise
    for c in e.conflicts:                            # changed in the workspace since the fork was made
        print(c["path"], c["current_revision"])      # redo your change on each, then put these in `seen`
```

This suits tens of files. A file is read from the fork and sent to the workspace again.

## Start again from a good revision

```python
fork = ws.forks.create("recovery", revision="r40")   # r40: the last revision before the bad change
# the agent works on in pricing/recovery; pricing itself is as the bad change left it
```

One file can also be put back in the workspace itself: `ws.restore(path, revision="r40", if_revision="r41")`.

## Removing

- `ws.forks.delete(name)`: the agent that made the fork, or an org admin.
- A fork that has forks of its own, and a workspace that has forks, are removed after their forks. An org admin
  removes a workspace and every fork under it at once: `ns.workspaces.delete("pricing", force=True)`, or
  `mist workspaces delete pricing --force`.

## The commands

```bash
mist workspaces forks create pricing run-42 --revision r40
mist workspaces forks list pricing
mist workspaces forks get pricing run-42
mist workspaces forks delete pricing run-42
mist workspaces changes pricing/run-42
```
