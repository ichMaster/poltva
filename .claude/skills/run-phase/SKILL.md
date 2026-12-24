---
name: run-phase
description: Runs one development phase from specification/Roadmap.md end to end - questions first, then building, code review, fixes and a commit without stopping - and handles what follows - the owner's fixes, changed decisions, and the final validation and push. Use when the user asks to run, start or continue a phase ("run phase 0", "виконай фазу 1", "продовжуй фазу"), asks for a fix or changes a decision (D3) while a phase awaits validation, or says the phase is validated ("все провалідовано").
argument-hint: "[phase number 0-5]"
---

# Run a phase

**Work with as many agents in parallel as the work allows.** This is the owner's standing instruction for every part of this skill. You plan, set the contracts, merge and decide; agents do the rest. See "Parallel work".

The owner answers questions once, before the work starts. After that the phase runs to its commit without stopping. The owner then reviews two files, asks for changes, and validates.

Requested phase: $ARGUMENTS

## Which part to run

Read the Status table in `specification/Roadmap.md` and pick:

| Situation | Go to |
| --- | --- |
| The phase is Not started | Part 1 |
| The phase is In progress | Resume: read its `decisions.md`, `git status` and `git log`, then its `plan.md` and `git worktree list`, and continue Part 2 where it stopped |
| The phase is Awaiting validation and the owner wants something changed, or edited files themselves | Part 3 |
| The owner says everything is validated | Part 4 |

With no number given, take the first phase that is not Validated. If the phase before the requested one is not Validated, say so and stop, unless the owner has explicitly said to go ahead.

## Files of a phase

| File | Language | Content |
| --- | --- | --- |
| `phases/phase-N/decisions.md` | English | Answers given before the start, every decision made on the way, the review report |
| `phases/phase-N/validation.md` | Ukrainian | What the owner has to check, and how |
| `phases/phase-N/plan.md` | English | Work packages: files owned, criteria, dependencies, branch, status |
| `phases/phase-N/evidence/` | | Screenshots and measurements that the two files refer to |

Start both documents from [templates/decisions.md](templates/decisions.md) and [templates/validation.md](templates/validation.md). Keep an empty `phases/.gdignore` so that Godot does not import the screenshots.

## Working time

The owner wants to see in the Roadmap how long Claude worked on each phase, by the clock.

- A stretch of work begins when the owner's message starts it and ends when everything has stopped: the report is written, and no agent or background command is running. Take both times from `date`, not from an estimate.
- Write the start into the table "Working time" of `decisions.md` as the first thing you do, in Part 1, 3 and 4, and the end just before the commit that closes the stretch. If a stretch broke off without an end, take the time of its last commit or file and say so.
- The time between two stretches, when the work waits for the owner, does not count. Waiting for answers to the questions in Part 1 does.
- In the Status table of the Roadmap keep the start of the first stretch, the end of the last one and the sum of all stretches, and update them in every commit that closes a stretch.

## Parallel work

- **Split as far as files allow.** A package is a piece that one agent can finish and test alone, in files no other package touches. Make packages small and numerous rather than few and large.
- **Launch everything that is ready at once**, all Agent calls in one message. Set no limit of your own. If the harness limits how many run together, start the next one as soon as a place frees up.
- **Do not wait for a whole wave.** When a package is merged, launch every package it was blocking.
- **Keep working while agents run:** merge, prepare the next packages, draft the documents. Do not redo an agent's work.
- **Run alone, with no agents or other builds active:** measurements of frame time, memory and load time, because parallel load distorts them.
- **Do yourself** what is smaller than writing the brief for it.

### Separate working copies

Agents that change files must not share a folder: Godot rewrites `.godot/` and scenes there. For each package create a worktree in the session's scratchpad directory, from the commit that holds the contracts:

```
git worktree add <scratchpad>/phase-N-<package> -b phase-N/<package>
```

The agent works only in that folder, by absolute path, runs `godot --headless --path <folder> --import` there first, and commits to its branch. Merge a branch as soon as its agent is done, run the tests, then remove the worktree and the branch. Agents that only read need no worktree.

### Brief for an agent

An agent sees nothing of this conversation. Give it: the goal; the folder; the files it owns, and that all others are read-only; the sections of `specification/` to read; the contracts; the IDs of its acceptance criteria; the owner's answers that concern it. Ask it to return: what it built, test results as they were, every decision by the rules in "Deciding", what it could not do, and any change it needs in files it does not own.

Agents never ask the owner, push, or edit the files in `phases/`, `specification/` or `CLAUDE.md`. You record their decisions, and you settle conflicts between them.

## Part 1. Before the start

1. Read all five documents in `specification/` and the decisions files of earlier phases. The phase's "What gets built" list is the scope; follow its links.
2. Check, in parallel, what the phase needs: `git status`, tools, export templates, accounts, recordings, hardware.
3. Collect every question that could stop the work later:
   - the phase's "Settle before starting" list and the open questions it touches;
   - *(proposed)* items it relies on, when they are expensive to change afterwards;
   - acceptance criteria that are unclear or cannot be checked on this machine;
   - permission to install software or add third-party code or assets;
   - uncommitted changes that were there before: whether to commit them first, as a separate commit.
4. Ask them all now, with AskUserQuestion, in several calls if there are more than four. Give each a recommended option and say what it affects. Do not ask what the documents already answer or what is cheap to change later; that becomes a decision in Part 2. If nothing is left to ask, start at once.
5. Create `decisions.md`. Record the base commit (`git rev-parse HEAD`, after any commit from step 3), the start of the work and the answers. Set the phase to In progress in the Roadmap. Write approved answers into `specification/` and remove their *(proposed)* marks.

## Part 2. The phase

Do not ask the owner anything in this part. If they write to you, follow it and record it as their decision.

### Deciding

When something is not settled, choose in this order: what the documents imply, then what is easiest to change later, then what is simplest. Write the decision into `decisions.md` **when you make it**, not at the end, because the conversation may be summarised or interrupted before then.

Record a decision when the owner could reasonably have wanted something else: how it plays, looks or sounds, a number, the structure of modules or data, a dependency, a departure from the documents, a criterion that was hard to meet. Do not record routine coding choices.

### Steps

1. **Plan.** Turn "What gets built" into packages in `plan.md`. Every item and every Test criterion belongs to exactly one package. Order them by real dependencies only: if a package needs just the interface of another, it does not wait for it.
2. **Set the contracts** yourself, quickly: signals, enums, class and method names, scene paths, fields of `balance.tres`, stubs that let every package run, and all files that many packages share, such as `project.godot`. Commit this locally as the starting point for the worktrees.
3. **Build** in parallel, one agent per package. Each writes the tests for its criteria along with the feature. Build nothing from later phases.
4. **Integrate.** Merge the branches, resolve conflicts, replace the stubs and run all tests.
5. **Check** every acceptance criterion of the phase and the common ones, C-1 to C-6, with agents in parallel where they do not disturb each other. Measure performance last and alone. Save evidence.
6. **Review.** Run `git reset --soft <base commit>` and `git add -A`, so that the whole phase is one staged diff, and look through the file list for anything that does not belong in the repository. Then run at the same time:
   - the `code-review` skill at level `high` on that diff; if it is unavailable, a reviewing agent for each module;
   - an agent that compares the build with `Design.md` and `UX.md`;
   - an agent that compares it with `Architecture.md` and the rules in `CLAUDE.md`;
   - an agent that checks whether each test really proves its criterion.

   Give reviewers the diff and the documents, not your opinion of the code. Verify each finding before acting on it.
7. **Fix** every confirmed finding, in parallel where the fixes touch different files, and run all tests again. For parallel fixes make a temporary local commit for the worktrees to start from, and repeat the soft reset afterwards. If the fixes were substantial, review them too. Put each finding into the review report: fixed, or left with the reason.
8. **Check again** every criterion that the fixes could have affected.
9. **Document.** Bring `specification/` and the Commands section of `CLAUDE.md` in line with what was built. Items that came from your own decisions are marked *(proposed)*.
10. **Write `validation.md`.** Run every command in it yourself first.
11. **Commit.** Set the phase to Awaiting validation, write down the working time and make one commit, `Phase N: <name>`. Check with `git log` that no temporary commits are left and with `git worktree list` that no worktrees are. Do not push.
12. **Report** in the owner's language: what can be launched, criteria passed and not passed, the decisions most worth a look, links to both files.

### When something cannot be done

Work around the obstacle and finish everything that does not depend on it. Then list it in `validation.md` under what does not work. This covers steps only the owner can do, such as entering a password, paying, recording a voice or measuring on hardware that is not here.

Never report a criterion as passed unless the check was run and passed. Do not lower a threshold, weaken or skip a test, or reword a criterion to make it pass. If a criterion fails after real attempts, it stays failed in the report.

Two cases end the phase early. Commit what is there, write both files, and explain:

- the phase's gate in the Roadmap fails on a criterion you can measure;
- going on would need something destructive, paid, or not covered by the answers from Part 1.

## Part 3. The owner's changes

Each request is one fix with one commit. If a message holds several separate requests, work on those that touch different files in parallel, in worktrees, and make a separate commit for each.

1. If the owner edited files by hand, look at the diff, keep their edits and include them. Do not revert them.
2. For a changed decision, update its entry: status Changed, the new choice, the date. Keep the old choice in the text. If other decisions depended on it, say which, and adapt them.
3. Make the change, and update `specification/` if it changes the design.
4. Run all tests and re-check the affected criteria. Review the diff with `code-review` at level `low`, or `high` if the change is large, and fix what it finds.
5. Update `validation.md`: mark what must be looked at again and remove what is out of date.
6. Add the stretch to the working time, and commit as `Phase N fix: <what changed>`. Do not push.
7. Say what changed and what to look at again.

Ask only if the request can be read in ways that lead to different results.

## Part 4. Validation and push

This part needs a clear statement that the whole phase is validated, such as "все провалідовано" or "phase 0 is validated". "Добре", "ok" or approval of one fix is not enough; if in doubt, ask.

1. If there are uncommitted changes, handle them as in Part 3.
2. Run all tests. If something fails, stop and report; do not push.
3. If a criterion is still failed or unchecked, name it. The owner's statement stands, so record it in the Roadmap as accepted with that exception. If the statement might not have taken it into account, ask first.
4. In `decisions.md` set every Open decision to Confirmed, and remove the matching *(proposed)* marks in `specification/`. Leave marks that this phase did not touch.
5. Set the phase to Validated in the Roadmap with its final working time, tick any items of the definition of done it proves, and commit as `Phase N: validated`.
6. Run `git fetch`, then `git push origin HEAD`. If the remote has commits that are missing here, stop and report. Never force-push.
7. Report the pushed commits. Do not start the next phase unless asked.

## Commits

- The soft reset in Part 2 is allowed only down to the base commit of this phase and only while nothing after it has been pushed.
- Commits made by this skill need no further permission. A push happens only in Part 4.
- Work on the current branch.
- Commit messages are in English and end with the attribution lines the session requires.
- The repository is public: no secrets, and no third-party code or assets whose licence does not allow redistribution. Record the licence of whatever is added.
- Build output and `.godot/` stay in `.gitignore`.
