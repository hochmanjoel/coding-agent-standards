# coding-agent-standards

How I work with AI coding agents, in two parts:

- **[`global/standards.md`](global/standards.md)** — my personal preferences and limits. One file per machine, loaded in every project.
- **[`templates/`](templates/)** — starter docs for a single project. `agent-docs init` copies them in once, and from then on they belong to that project.

Nothing syncs. Preferences live in one place, so there are no copies to keep up to date.

## Set up a machine

```sh
curl -fsSL https://raw.githubusercontent.com/hochmanjoel/coding-agent-standards/main/install.sh | bash
```

This clones the repo to `~/.local/share/coding-agent-standards` and puts `agent-docs` on your PATH. `install.sh` is short, so you can read it before running it.

Then link the global standards for the agents you use. `ln` refuses to replace a file that's already there.

```sh
# Claude Code
mkdir -p ~/.claude
ln -s ~/.local/share/coding-agent-standards/global/standards.md ~/.claude/CLAUDE.md

# Codex
mkdir -p ~/.codex
ln -s ~/.local/share/coding-agent-standards/global/standards.md ~/.codex/AGENTS.md
```

To pick up later changes to the standards, templates, or tool, run the installer again.

**Global files stay on your machine.** Cloud agents and collaborators only see what's in the repo, so the project `AGENTS.md` repeats a few essential limits.

## Set up a project

```sh
cd my-project
agent-docs init
```

This creates any of these files that don't exist yet. It never changes existing files, so it's safe in a project that already has some of them.

| File | Purpose |
|---|---|
| `AGENTS.md` | Pointers to the other docs, project-specific rules, and essential limits |
| `CLAUDE.md` | Symlink to `AGENTS.md` (a copy where symlinks aren't available) |
| `DEVELOPMENT.md` | Install, run, test, and build commands, plus gotchas |
| `DECISIONS.md` | Append-only log of decisions and rejected options |
| `RESEARCH.md` | Things tried, including dead ends |
| `TODO.md` | Short priority list, not a bug tracker |
| `CHANGELOG.md` | User-facing changes, in Keep a Changelog format |

Fill in `DEVELOPMENT.md`, add any project rules to `AGENTS.md`, and commit.

## Moving a project from 1.x

See the 2.0.0 entry in [`CHANGES.md`](CHANGES.md).

## Enforcing hard limits

Written instructions can be missed. For limits that must hold, such as blocking force-pushes or `.env` reads, also use branch protection and your agent's permission settings or hooks.

## Working on this repo

```sh
bash tests/test_agent_docs.sh
```

The tests use temporary directories, not your real projects. To use a different copy of the repo, set `AGENT_DOCS_SOURCE=/path/to/repo`.

Record notable changes in `CHANGES.md` and update `VERSION`.
