# Handoff

Write the session handoff so the next session starts exactly where this one ended.

1. Write one when any of these hits: the session is ending, context is running heavy, or a milestone just landed.
2. Start it: `os/scripts/new-handoff.sh <topic-slug>`. It copies `_templates/handoff.md` into `os/handoffs/` as `YYYY-MM-DD-HHMMSS-<topic-slug>.md` — timestamp first — fills in "Saved as", and links the previous handoff under "Continues from", so the links form a chain back through every session (see `os/handoffs/README.md`). Its last line is the new file's path.
3. Fill it in: a title in words, what was done, what is in flight, the exact next step, open questions for the owner. If this session runs other sessions, do the section below first.
4. Sync it, so it is pushed, not stranded on one machine: `os/scripts/sync.sh "handoff: <topic>" --receipt "handoff: <summary>" -- <the handoff's path>`. Sync regenerates STATUS.md and DESK.md — DESK names the newest handoff in each chain, so it goes stale the moment you write one.
5. Reply to the owner with the handoff's path first, as a link. The path is all the next session needs, so it never sits under a summary.

## If this session runs other sessions

Every one with unfinished work hands off too, in its own file in its own folder. A finished
one gets one line. A subagent or workflow gets no handoff, but a folder it left unmerged work
in gets a row.

1. Ask early: at 75% of the usage window, not at the end, or a session can hit the limit before
   it answers. Ask it to commit first, then write. Never message a session stopped to save
   usage: the message restarts it.
2. Judge each handoff by git, run in that session's folder, never by what the session says:
   `git log -1 --format=%h -- <handoff>` gives its last commit; none means **out of date**. Then
   `git status --short` and `git log --oneline --no-merges --first-parent <that commit>..HEAD --not main`
   (`main` is that repo's main branch).
   Both empty means **current**. Files left out on purpose don't count, if the handoff or the
   table names them. Anything else means **out of date**.
3. No answer, or cut off: don't wait, and don't write in its folder. Mark it **cut off** and put
   what `git diff` and its last messages show under the table. Its first next step is to
   finish its own handoff.
4. Fill in the template's "Sub-sessions" table, each next step taken from that session's own
   handoff. Every open item has one owner: a named session, this one, or the owner. Write what
   could go wrong as "if X, then Y". Say how work is checked and merged, and name any branch
   that already contains another's work.
5. Run step 2 again right before syncing, and put that time on the table.
6. Give the owner only the main handoff's path.

## Picking up a handoff that has sub-sessions

The owner giving you the main handoff is the go-ahead to continue its sub-sessions, two at a
time at most. Say what it will cost, then start; don't wait for another yes.

1. Rerun the git check, see which sessions are working (your app's session list), and give the
   read-back.
2. **Working now:** leave it running. Never clear it or start another in its folder.
3. **Current and idle:** clear that session, then send it "take over from <its handoff>". If the
   app refuses to clear it, start a fresh session with that message, in the folder the table
   names, on the same model and effort as the old one. Leave the old one stopped. Never have two
   sessions working in one folder: after a usage reset, stop any old one that restarted itself.
4. **Out of date or cut off, and idle:** don't clear it yet, because its chat may hold things
   nobody wrote down. Have it finish its handoff first, then do step 3. If it stopped at the
   usage limit, wait for the reset. If it can't answer, start a fresh session from its handoff
   plus `git status` and `git diff`.
5. **Finished, or waiting on the owner:** leave it alone.
6. Each one reads back its job and next step before changing anything. Check that against its
   handoff.
7. Update the table with any new session ids. Start the next one when one finishes and there
   is usage left.

Receipt: the `--receipt` above — `YYYY-MM-DD handoff: <summary>` in os/worklog.md.
