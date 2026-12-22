# Handoff: <topic>

**Saved as:** `os/handoffs/YYYY-MM-DD-HHMMSS-<topic>.md`
**Continues from:** <link to the previous handoff, or "none — chain start">

## Where things stand

<2–5 lines, plain past tense: what this session actually did.>

## Sub-sessions

<Only if this session runs others; otherwise delete this section.>

**Before touching anything:** rerun the git check (step 2 of "If this session runs other sessions" in
`os/playbooks/handoff.md`), since these rows go stale within hours. Then tell the owner, in two or
three lines, the job, the next step and any row that changed, and continue the sub-sessions as
"Picking up a handoff that has sub-sessions" there says.

Checked by git at <HH:MM>:

| Part | Session | Model and effort | Folder | Handoff file | State (current / out of date / cut off / finished) | Uncommitted files | Next step |
|---|---|---|---|---|---|---|---|
| <part> | <id> | <model, effort> | <path> | <path in that folder> | <state> | <count, or names> | <one step> |

- If <what could go wrong>, then <what to do>.
- Checking and merging: <the checks, the merge order, which branches contain another's work>

## Next steps

1. <most important first — concrete enough for a cold start; name who owns it if not this session>
2. <…>

## Open questions

- <anything waiting on the owner's call>

## State notes

- <branch, uncommitted files, half-done edits — whatever the next session must know
  before touching anything>

<!-- Before saving: receipt line in os/worklog.md, then run os/scripts/gen-status.sh.
Full procedure: os/playbooks/handoff.md. -->
