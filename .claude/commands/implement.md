---
description: Plan and implement a GitHub issue end-to-end on a new branch, then commit, push, and open a PR
argument-hint: <issue-number>
allowed-tools: Bash(gh issue view:*), Bash(gh repo view:*), Bash(gh pr create:*), Bash(gh pr view:*), Bash(git fetch:*), Bash(git checkout:*), Bash(git switch:*), Bash(git branch:*), Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*), Bash(git push:*), Bash(bundle exec:*), Bash(bin/setup:*), Bash(bin/console:*), Bash(grep:*), Bash(rg:*), Bash(ls:*), Bash(find:*), Read, Edit, Write, Glob, Grep
---

Plan and implement GitHub issue **#$ARGUMENTS** in this repo, end-to-end, on a fresh branch. Once the suite is green, commit, push, and open a PR that closes the issue on merge.

## What to do

1. **Fetch the issue.** Run `gh issue view $ARGUMENTS` (and `gh issue view $ARGUMENTS --comments` if there are comments) to read the title, body, and any discussion. Do **not** pass `--repo`.

2. **Create a branch from a fresh `origin/main`.** If `git status` shows uncommitted changes, stop and ask — they would follow you onto the new branch and into the PR. Otherwise run `git fetch origin main`, then `git switch -c <slug> origin/main`, where `<slug>` is `issue-$ARGUMENTS-<short-kebab-summary>` (e.g. `issue-87-anchor-button-phlex-helpers`). Keep it under ~50 chars. If the branch already exists, `git switch <slug>` instead.

3. **Plan before coding.** Produce a short plan covering:
   - Which files you'll touch or create
   - For new rules: the WCAG principle directory under `lib/a11y/lint/rules/`, the rule class name (see CLAUDE.md "Rule Scoping Convention"), and whether it has an HTML/helper pair
   - Tests to add (ERB + Phlex parity per `.claude/rules/testing.md`)
   - Dummy app fixtures to add in `test/fixtures/dummy_app/app/views/home/home.html.erb` and any Phlex view
   - Open questions, if any — ask once, then proceed

4. **Implement the plan.**
   - Follow `CLAUDE.md` (rule scoping, node interface, configuration loading) and `.claude/rules/testing.md` (no `setup`, all three calling styles for `ruby_code` rules, ERB/Phlex parity, inline HEREDOC fixtures).
   - For new rules: register the rule, add good/bad examples to dummy app fixtures, and add a docs page under `docs/src/rules/` if the issue is adding a user-visible rule.
   - Add an entry under `[Unreleased]` in `CHANGELOG.md` for any user-visible change (bug fixes, new rules, behavior changes). Skip for internal refactors and test-only changes.

5. **Run the suite until green.** `bundle exec rake` runs tests + RuboCop. Iterate on failures. If a fix is non-obvious, surface it before grinding.

6. **Commit, push, and open a PR.** Only once `bundle exec rake` is green:
   ```
   git add <the files you changed>
   git commit -m "<imperative subject>"
   git push -u origin <slug>
   gh pr create --title "<same subject>" --body "<short summary>

   Closes #$ARGUMENTS"
   ```
   - Stage files by path rather than `git add -A`, and check `git status` first so nothing unrelated rides along.
   - Match the subject style in `git log --oneline -20` (e.g. `Fix Phlex anchor/button false positives on forwarded &block`). Leave off the `(#N)` suffix — the squash merge adds it.
   - The `Closes #$ARGUMENTS` line is what closes the issue when the PR merges. Do **not** pass `--repo`.

7. **Report.** In your final reply:
   - Print the PR URL and the branch name
   - Summarize what changed (files added/modified, tests added)
   - Confirm `bundle exec rake` is green

## Out of scope

- Merging the PR
- Cross-repo support
- Picking the issue automatically (always passed explicitly)

## Style notes

- Plan first, code second. A 5-line plan beats a 50-line one.
- Match the conventions of recent rules and recent commits — skim `git log --oneline -20` and a nearby rule file before inventing a new pattern.
- If the issue is ambiguous, ask **one** round of clarifying questions before implementing — voice input drops context, but too many questions defeat the point.
