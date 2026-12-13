# AGENTS.md

The entry point for coding agents (Claude Code, Codex, Copilot, Cursor and others) and people working on the specification of Emela and the proposals that change it.

- The process is in `README.md`. The template of a proposal is `TEMPLATE.md`.
- `spec/` is the specification. A change that alters meaning is made in a pull request that adds a proposal; a change that does not (typos, wording) is made in a pull request without one. [emela-lang/emela](https://github.com/emela-lang/emela) has a copy that emela-bot updates; it is never edited there.
- Look things up with the tool in `tools/spec`: `emela run tools/spec -- <index|show|refs|proposals|check|ready> ...`. Run `check` after any change to `spec/` or `proposals/`.
- Proposals and changes to `spec/` are in English. Discussions (local drafts, pull request descriptions, reviews and comments) may be in Japanese.
- Do not explain behavior by analogy with other languages or implementations ("the same as X", "like X"). Name the concept and state the rule.
- An agent does not approve, reject, veto or merge a proposal, and opens a pull request only when asked.

## Skills

Skills are in `.agents/skills/` in the [Agent Skills](https://agentskills.io/specification) format. The directories of the same names in `.claude/skills/` are links to them.

| Skill | When to use it |
|---|---|
| `emela-proposal` | To refine a proposal draft with its author, open its draft pull request, and review a proposal's pull request |

Looking up the specification (`emela-spec`) and implementing an adopted proposal (`emela-implement`) are skills of emela-lang/emela.
