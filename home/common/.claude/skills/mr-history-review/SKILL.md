---
name: mr-history-review
description: Review and clean the commit history of a merge request (pull request) branch before merging. Use when the user asks to review, clean or tidy the history or commits of a branch, MR or PR. Makes the history atomic, judged against the target branch, and Conventional Commits compliant by folding the fix-up commits born from the review exchanges, then force-pushes with lease.
---

# Review the history of a merge request

Goal: a history that respects **atomicity** (one logical change per commit) and **Conventional Commits** (`type(scope): imperative subject`), without the superfluous commits born from the fixes made while discussing the merge request (corrections, reverts, "restore", "fix the previous commit").

This is **not** "squash everything into one commit": keep several commits when the merge request brings several distinct logical changes to the target branch.

Run this review whenever the user asks for it, and only then: their request is the authorization to rewrite the history of the branch. Asking to review, clean or tidy the history of the branch means rewriting it. A request that only asks for an opinion on the commits ("are the commits fine?", "look at the history") is not that authorization: report the findings and ask before any rewrite. Once authorized, do it, then stop and wait for their ok to merge. Without such a request, a code change on an existing merge request is a new commit of type `review` on top of the branch (a normal type only when it is a new logical change seen from the target branch), and nothing is amended, rebased or force-pushed.

In the steps, `<base>` is `origin/<main>`, `<main>` being the target branch of the merge request (usually `master` or `main`). Always the remote ref: the local branch may be stale. `<fork>` is the commit the branch was cut from.

## Atomicity is judged from the target branch

The unit is the change the merge request brings to `<base>`, not the steps the work took on the branch. For each commit, ask: *seen from `<base>`, is this a separate logical change?*

- Two commits that are distinct on the work branch but a single change seen from `<base>` are **one** commit. Typical case: a commit adds a feature that does not exist in `<base>`, and later commits fix, complete, rename, document or refactor that same new feature. From `<base>` there is one change, the addition of the feature: one commit.
- The type of a later commit does not decide. A valid `fix`, `docs` or `refactor` commit that only touches what the branch itself introduced is folded: a bug that never existed in `<base>` is not a fix for `<base>`.
- Commits stay separate when they are distinct from the point of view of `<base>`: the fix of a bug that exists in `<base>`, another feature, a preparatory refactor of code that exists in `<base>`.
- The type and subject of a resulting commit describe the change seen from `<base>`: a feature and its later fixes give one `feat`, not a `fix`.

## Steps

1. **Look.**
   - `git status --porcelain` must be empty: stop and tell the user if there are uncommitted changes (they would be folded silently into the new commits).
   - `git fetch`, then `<fork>=$(git merge-base <base> HEAD)`: reset and log on the fork point, never on `<base>` itself. If `<base>` has moved since, the tree of the branch is still the one to keep, and the rewrite does not revert the changes of the base.
   - `git log --format='%h %G? %an <%ae> %s' <fork>..HEAD`. Compare the authors with `git config user.email`: stop if a commit is from someone else, do not rewrite what another person may have pulled.
   - `git rev-list --merges <fork>..HEAD` must print nothing: a merge commit on the branch would be flattened by the reset, so stop and ask the user.
2. **Backup.** `git branch backup/<branch>` and note `<sha>=$(git rev-parse origin/<branch>)` (after the `git fetch` of step 1): the remote tip, which is the expected value of the remote branch for the push. A branch that was never pushed has no `origin/<branch>`: there is then no `<sha>` and no lease, skip it and see step 7. It can differ from the local `HEAD`, so never take `HEAD` for it. The backup ref is the safety net and the reference for the checks below.
3. **Group.** Partition what the merge request brings to `<base>` (`git diff <fork> HEAD`, and `git log -p <fork>..HEAD` to see which commit touches what) into logical changes, as defined above: each part is one commit of the result. Test every commit: does it modify something that exists in `<base>`, or only something added earlier in the branch? In the second case, fold it into the commit that added that thing, whatever its type. Start with the `review` commits (`git log -E --grep='^review(\(|:|!)' <fork>..HEAD`: the type given to the commits added on top of the branch to fix something already in it) and fold each one into the commit it fixes. A `review` commit that fixes nothing in the branch (it touches code that exists only in `<base>`) is not folded: give it a normal Conventional Commits type and keep it as its own commit. Fold the same way the other fix-ups, reverts of a first attempt, "restore"/"re-add" commits, typo and formatting fixes born from the review. A preparatory change to code that exists in `<base>` (a refactor, a doc fix) is placed before the main commit, the main commit being the most recent.
4. **Rewrite.** `git reset <fork>` (mixed: the working tree keeps the final content, nothing stays staged), then one commit per group by staging its files by name (`git add <files>`; if one file is shared by two groups, split it without any interactive command: either stage a prepared patch with `git apply --cached <patch>`, or write the intermediate version of the file, stage and commit it, then restore the final content before the next group; when the split is not clean, keep both changes in one commit and say so). Never `git commit -a`. Use `git commit -S` and end the message with the `Co-Authored-By` line given by the session. If signing fails, stop and tell the user: do not commit unsigned and do not change the signing configuration.
5. **Check the messages.** Each one has a Conventional Commits type and scope that describe the change seen from `<base>` (a `feat` when the branch adds the feature, even if the last commit folded into it was a `fix`), an imperative subject in the present tense with no trailing period, a body only when the why is not obvious, and does not describe removed history ("restore X", "revert Y", "fix previous commit"). No commit of type `review` remains in the rewritten history: `git log --format=%s <fork>..HEAD | grep -Ec '^review(\(|:|!)'` prints 0 (the exit status is then 1, which is the expected result here).
6. **Check nothing changed.** All of these must hold before pushing, otherwise `git reset --hard backup/<branch>` and start again:
   - `git diff backup/<branch> HEAD` is empty: the final tree is identical, only the history is cleaner.
   - `git status --porcelain` is empty: no file was left out of a group (a forgotten file is still on disk, so the tree diff alone would not see it).
   - `git log --format='%h %G?' <fork>..HEAD` shows `G` for every commit (`U`, good signature of an unknown validity, is accepted too). Any of `N B E X Y R` means the commit is unsigned or its signature is bad: stop. A commit may come out unsigned when `commit.gpgsign` is not set.
7. **Push.** `git push --force-with-lease=<branch>:<sha> origin <branch>`, with the `<sha>` of step 2, so a commit pushed by someone else in the meantime is never overwritten. Never a plain `--force`. A branch that was never pushed has nothing to overwrite and no `<sha>`: `git push -u origin <branch>`.
8. **Update the merge request.** Fix its title and body if they mention the removed commits, with the CLI or the API of the hosting platform (GitHub, GitLab or equivalent). Send the title as a literal string: some tools read a value starting with `@` as a file name, or turn a number into a JSON number.
9. **Clean up and report.** Delete the backup ref once the push succeeded and the checks passed. Tell the user which commits were folded and which remain (hash, subject), and wait for their ok before merging.
