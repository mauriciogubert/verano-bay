# Project state

Read this first at the start of every session. Update it at the end of every task.

## Phase

Phase 0, in progress.

## Last done

Tasks 2–9 code. Tasks 2, 3, 4, 5 and 8 are complete (54 Lune tests passing). Tasks 6, 7 and 9 have their code and tests in place, and a Lune simulation passes; each still needs its Studio check (see Next step).

## Next step

Run the Studio checks, in order: Task 6 step 6 (boot lines), Task 7 step 6 (Ping round trip, bad type, rate limit), Task 9 steps 5–9 (persistence, tampering, leave during load, session stolen, live server). Then Task 10 (Server Authority spike) and Task 11 (sign-off).

## Open bugs

none

## Assumptions

none

## Partner tasks

Claude is doing all setup it can reach. These need your accounts or your computer:

- Create the GitHub repo `verano-bay` (one click on the form Claude sends), so this code can be pushed and CI can run.
- On your computer, in Roblox Studio: publish a Baseplate as **Verano Bay (Dev)** under your account, and turn on Game Settings → Security → **Enable Studio Access to API Services**.
- Let Claude reach Studio: Studio Assistant → MCP settings → **Enable Studio as MCP server**, and run Claude Code on the same computer (or connect it through Remote Control). Claude then runs the Studio checks for Tasks 6, 7, 9, 10 and 11.
