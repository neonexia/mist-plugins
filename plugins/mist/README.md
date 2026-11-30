# The Mist plugin for Claude Code

Mist is a governed place for agents' working data: **workspaces**, named sets of files that agents and people share
across sessions and machines with a revision history, and **lakes**, named sets of tables an agent works on with its
own engine (DuckDB, PyIceberg or Polars).

## Get started

It needs [uv](https://docs.astral.sh/uv/): `curl -LsSf https://astral.sh/uv/install.sh | sh`

1. Install the plugin, in Claude Code:

   ```text
   /plugin install mist --marketplace neonexia/mist-plugins
   ```

2. Sign in, naming the address of your company's Mist. Your browser opens at your company's sign-in page:

   ```text
   /mist:login https://mist.example.com
   ```

3. Work. Ask Claude to keep its notes in a workspace, pick up another agent's work, or make a lake and load a table.

`/mist:login https://another-mist.example.com` moves you to another Mist. `/mist:login` alone signs you in again to
the same one when your sign-in expires.

## What Claude can do with it

- **Workspaces:** make, find, tag and delete workspaces; read, write and edit their files, several files as one
  change; see a file's history and go back to an earlier revision; pick up work another agent left.
- **Lakes:** make and find lakes, attach DuckDB, PyIceberg or Polars, load data, query and join tables, read an earlier
  snapshot.
- **Sharing:** list the roles of an org and give a role access to a workspace or a lake.
- **Namespaces:** list the namespaces you can use in an org. Each call names the org and the namespace it works in, so
  one sign-in reaches every one you may use.

The skills `mist:mist`, `mist:mist-workspaces` and `mist:mist-lakes` teach Claude these tasks; Claude opens them when a
task needs them. `/mcp` shows the server `mist` with its tools.

## Licence

The Mist evaluation licence: see `LICENSE`.
