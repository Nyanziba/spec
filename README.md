# Emela RFCs

Proposals to change the specification of Emela (the language, the standard library, the targets and the tools). A proposal is reviewed in a pull request to this repository that adds its file together with its changes to `spec/`. Two members of the Core team adopt it by approving the pull request. Anyone can write one, from a branch or from a fork, and every step is the same for a person and for an LLM.

The specification itself lives in [emela-lang/emela](https://github.com/emela-lang/emela) (`spec/`). `spec/` in this repository is a copy of it, kept so that a proposal shows its change to the specification as a diff.

## Layout

| Path | Contents |
|---|---|
| `proposals/<slug>.md` | Proposals under review, adopted or implemented |
| `proposals/rejected/<slug>.md` | Rejected proposals, kept as they stood |
| `proposals/vetoed/<slug>.md` | Proposals adopted by the Core team and then vetoed |
| `proposals/drafts/` | Local drafts. Not committed (`.gitignore`) |
| `spec/` | The copy of `spec/` of emela-lang/emela |
| `TEMPLATE.md` | The template of a proposal |

## When to write a proposal

Write one for a change that alters meaning (`spec/README.md`, "Changing the specification"):

- adding or changing syntax, typing rules or semantics
- adding or removing diagnostics, or changing their codes
- changing the scope or the commitments of the standard library (`[lib]`, `[api]`)
- changing observable behavior of targets and tools
- deciding a question in `spec/open-questions.md`

A typo, a wording fix, or an inconsistency whose answer is fixed by the rest of the specification is fixed directly in emela-lang/emela, not here.

A problem that is not yet shaped as a proposal (a gap, a request, an idea to discuss) can be filed as an issue in this repository first. When it becomes a proposal, its pull request refers to the issue.

## Language

Discussion may be in Japanese: the local draft, the pull request description, reviews and comments. The changes to `spec/` are in English from the start. The proposal file is in English before it is marked ready for review.

## Flow

```text
local draft ──> draft pull request: proposals/<slug>.md + spec/
                   └── ready for review ──> 2 approvals from Core ──> merged (accepted)
                                                                        ├── transcription to emela-lang/emela
                                                                        └── implementation issue in emela-lang/emela
```

### 1. Local draft

- Copy `TEMPLATE.md` to `proposals/drafts/<slug>.md`. The slug is lower case with `-`, and stays the proposal's file name.
- Refine the draft in discussion with an LLM before opening a pull request. The LLM acts as the other side of the discussion: it points out weak motivation, alternatives, conflicts with other sections of the specification, counterexamples, and the results of prototypes (the `emela-proposal` skill).
- One draft holds one decision. When it depends on another decision, write that as a separate draft and refer to it in `requires`.

### 2. Pull request

- Move the draft to `proposals/<slug>.md` with `status: draft`, apply its changes to `spec/`, and open a draft pull request against `main`.
  - Title: `proposal: <title>`
  - Commit type: `docs(proposal): ...`
- A pull request that adds a proposal MUST change `spec/`, and a pull request that changes `spec/` MUST add a proposal (CI fails otherwise). The proposal holds the reasons; the diff of `spec/` is the change itself, and the review comments on its lines. Give new sections a name in the heading, and keep the names of existing sections even if numbers shift.
- Do not edit `spec/history.md`, and do not fill in `pr`, `decided` or "Decision". The bot writes them.
- While the pull request is a draft, open questions may remain. They are what the discussion is about.
- When `spec/` of emela-lang/emela has moved under the proposal, rebase onto `main`.

### 3. Review and adoption

Mark the pull request ready for review when the proposal has no open questions left and is in English. CI then checks it (`spec ready`: `status: draft`, no open questions, no Japanese text, and `spec check`). A draft pull request skips this check.

The pull request is merged when two members of the [Core team](https://github.com/orgs/emela-lang/teams/core) other than its author have approved its head commit. The ruleset of `main` enforces this:

- Only approvals from members of the Core team count: write access to this repository is given only to the Core team (and emela-bot). Anyone may review and approve; other approvals are welcome and do not count toward the two.
- A new commit dismisses the approvals given before it.
- A review that requests changes blocks the merge until it is resolved. A Core member who thinks the proposal should be revised, not rejected, requests changes.
- Every review conversation is resolved before the merge.

Merging a pull request that adds a proposal adopts it. Any Core member may merge once the conditions hold.

### 4. Rejection and withdrawal

- A pull request is rejected when two members of the Core team other than its author comment `/reject` followed by the reasons. The bot closes it and keeps the proposal, with `status: rejected` and the reasons in "Decision", in `proposals/rejected/<slug>.md`.
- The language's author (Allianaab2m) rejects a pull request alone with `/reject`.
- A pull request closed without `/reject` (withdrawn by its author) records nothing.

### 5. Veto

The language's author keeps the right to veto an adopted proposal until it is `implemented`. The author comments `/veto` followed by the reasons on the merged pull request. The bot then:

- moves the proposal to `proposals/vetoed/<slug>.md` with `status: vetoed` and the reasons in "Decision"
- opens a pull request in emela-lang/emela that reverts the transcription of its changes to `spec/`
- closes the implementation issue as not planned

When the implementation already depends on the change, the revert of `spec/` does not apply and is done by hand together with the implementation. A proposal that is `implemented` is not vetoed; reversing it takes a new proposal.

### 6. After adoption

When a pull request that adds a proposal is merged, emela-bot:

1. writes `status: accepted`, `pr` and `decided` into the proposal, and the approving reviews (their authors and bodies) into "Decision", on `main` of this repository
2. opens a pull request in emela-lang/emela with the label `rfc-transcription` that applies the same changes to `spec/` (`git apply --3way`) and adds an entry to `spec/history.md`, and adds it to the merge queue. The transcription is not reviewed again: it is the diff the Core team approved. Its commit is authored by emela-bot, with the author of the proposal's pull request in a `Co-authored-by` trailer
3. when the transcription is merged, opens an issue `Implement: <title>` in emela-lang/emela with the label `implementation`, and writes it into `implementation` of the proposal

When the changes do not apply (`spec/` of emela-lang/emela changed the same lines after the proposal was opened), the transcription fails and is applied by hand. Do it soon: the copy of `spec/` is not updated while a transcription is open (see "The copy of `spec/`"), so new proposals are written against a stale copy. When two transcriptions change `spec/history.md` at once, one of them conflicts; run the workflow again by hand with the pull request's number.

The new proposal, its adoption, rejection and veto are posted to Discord.

### 7. Implementation

- The person who implements the proposal, who may not be its author, assigns themselves to the implementation issue. An issue with no assignee is open for anyone to take.
- The proposal is implemented following `spec/` (the `emela-implement` skill). Its pull request starts its description with `Implements: emela-lang/rfc/proposals/<slug>.md`.
- A proposal implemented as an experimental feature (`[intro.experimental]`) stays `accepted`, and its implementation issue stays open: the pull request refers to the issue with `Refs #<issue>`, not `Closes`. The pull request that makes it stable closes the issue.
- When the implementation issue is closed as completed, emela-bot sets the proposal's `status` to `implemented`.

## The copy of `spec/`

`spec/` of emela-lang/emela is the specification; `spec/` here is its copy.

- Only pull requests that add a proposal and emela-bot change `spec/` here. A change of the specification that needs no proposal is made in emela-lang/emela.
- When `spec/` changes on `main` of emela-lang/emela, emela-bot pushes it to `main` here.
- While a transcription (`rfc-transcription`) is open, the copy is not updated; otherwise an adopted change would be overwritten by the specification that does not have it yet. The merge of the transcription updates the copy.

## Status

| `status` | Meaning |
|---|---|
| `draft` | Under review in an open pull request |
| `accepted` | Adopted. Its changes are in `spec/`. It may be implemented as an experimental feature |
| `implemented` | Implemented and not experimental. No longer subject to veto |
| `rejected` | Rejected. Only in `proposals/rejected/` |
| `vetoed` | Adopted, then vetoed by the language's author. Only in `proposals/vetoed/` |

An LLM does not approve, reject, veto or merge a proposal, and opens pull requests only when asked.

## Front matter

```yaml
---
title: Arguments for handler init
authors: [Alliana]
status: draft           # draft, accepted, implemented; rejected and vetoed in their directories
issue: emela-lang/emela#374   # an issue the proposal came from, if any
touches: [effect.handler, effect.with, effect.layer, grammar.decl]
requires: []            # slugs of proposals that must be accepted first
related: []             # slugs of related proposals
pr: 12                  # written by emela-bot
decided: 2026-01-01     # written by emela-bot
implementation: emela-lang/emela#1234   # written by emela-bot
---
```

- `touches` lists the names of every section the proposal changes (`spec/README.md`, "Section names"). A new section is written with its planned name and `(new)` (`ext.c-host (new)`).
- `issue` names the repository of the issue (`emela-lang/emela#374`, `emela-lang/rfc#3`).
- `pr` is the number of the proposal's pull request in this repository. Proposals adopted before this repository existed name their pull request in emela-lang/emela (`emela-lang/emela#380`).
- `implementation` is the implementation issue. emela-bot writes it when it opens the issue, and uses it to close the issue on a veto and to find the proposal when the issue is closed.

## Sections

In the order of `TEMPLATE.md`:

| Section | Contents |
|---|---|
| Summary | What changes, in two or three sentences. It becomes the entry in `spec/history.md` |
| Motivation | What the current specification cannot express or makes hard, shown with real code |
| Proposal | Syntax, meaning and typing rules, with the code users write first |
| Diagnostics | Diagnostics added, changed or removed. "Code to be assigned" when not decided |
| Compatibility | Whether programs that compile now stop compiling or change meaning, and how the change is released (`docs/release.md` in emela-lang/emela) |
| Implementation | The crates to change, and the results of any prototype |
| Alternatives | Syntax and design alternatives, and why they were not chosen |
| Prior art | Related concepts, and the languages or papers that have them, named by concept |
| Open questions | Undecided points, one per item. Empty before ready for review |
| Decision | The approving reviews, or the reasons of a rejection or a veto. Written by emela-bot |

Proposals adopted before changes to `spec/` were part of their pull request also have a "Specification changes" section, with the text that was pasted into the specification.

## Writing

- Use the requirement keywords and terms of `spec/glossary.md`.
- Do not explain by analogy with other languages or implementations ("the same as X", "like X"). Name the concept and state the rule. Mention other languages only in "Prior art", and even there lead with the concept.
- Put what is not certain in "Open questions" rather than hedging in the text.
- Refer to sections of the specification by name (`[effect.handler]`).
- Code examples match the output of `emela fmt`.
