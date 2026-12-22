# Global instructions

## Working on a change (bugfix, feature)

- One branch (`feat/<topic>`, `fix/<topic>`, `refactor/<topic>`) and one pull request (merge request) per point. Stay on the work branch after pushing.
- Never merge before the user says ok: wait for their validation, then follow "Merging a pull request" and re-list the remaining points.
- Commits follow Conventional Commits (`type(scope): imperative subject`) and are atomic: one logical change each. Add the files by name (never `git commit -a`), sign the commit, and end the message with the `Co-Authored-By` line given by the session.
- The most recent commit of a branch is its main subject, the one the pull request title describes. What prepares it (a refactor, a fix of code that exists in the target branch) or is independent of it comes before it. Create the commits in that order from the start, so that the history review has nothing to reorder (`review` commits aside: they are temporary and folded at that review).
- Pull request body: `## What changes`, `## Why` (when a choice was made), `## Checked` (what was really run, with the result), `## Not run` (what was not, and why), then the Claude Code line given by the session. Be plain about what is untested.
- To update the title or the body of an existing merge request, use the CLI or the API of the hosting platform (GitHub, GitLab or equivalent); if the CLI command fails (a deprecated feature, for example), call the API directly, with the body read from a file.
- Signing: if `git commit` fails because the signing key cannot be loaded (for example a key file that is a link into a filesystem that is not mounted), do not touch the git config. First check whether the key resolves; if it does not, load the private key into a temporary `ssh-agent` (no passphrase) and give the public key inline for this command only: `git -c user.signingkey="key::<public key>" commit ...`. Stop the agent afterwards, so that no process holding the key stays running. Check the result with `git log -1 --pretty='%h %G?'` (`G` = good).
- A code change on an existing merge request is applied as a **new commit** on top of the branch: never amend, rebase or force-push the existing commits to apply it. Its type is the non-standard `review` (`review(<scope>): <what is fixed>`: the subject says what the fix does, not that a review happened), so these commits are easy to recognise and to fold later. If the project uses commitizen (its `.czrc` may be global or local to the project), its `cz` prompt only offers a fixed list of types without `review`: make this commit with `git commit` directly, after checking that no hook or CI rule restricts the types. If the added commit is a new logical change seen from the target branch, atomic by itself, it keeps a normal Conventional Commits type instead: a fix of something this merge request introduced is not one.
- A review command that applies its fixes itself (`/code-review --fix`) prints its report straight to the user and commits nothing. As soon as you see such a report with its fixes uncommitted, summarise it in the conversation language, commit the fixes as `review` commits and push them on the open pull request.
- The review of the commits (skill `mr-history-review`) is done whenever the user asks for it, and only then.

## Merging a pull request

When the user says "merge" (about a PR), first list the commits of the branch (`git log <target>..<branch>`). If any has the type `review`, **stop**: do nothing (no merge, no branch deletion), tell the user that these temporary commits are still there and name them, and wait. They decide whether to run the history review (skill `mr-history-review`) first or to merge as is; only an explicit answer after the warning allows the merge. Otherwise, do all of these, in order:

1. Merge the PR in the standard way, with a merge commit. Always, never squash nor rebase: the history of the branch stays visible.
2. Delete the remote branch.
3. Delete the local branch.
4. Switch back to the main branch and pull it (`git pull --rebase`).

## Opening a URL in the browser

Open every pull request you create in the user's browser **exactly once**, and still give the link in the reply. Use the usual opener first (the browser option of the platform CLI, or `xdg-open <url>`).

On WSL, if no opener is available (no `xdg-open`/`wslview`), fall back to the Windows one: `explorer.exe "<url>"`, or `/mnt/c/windows/explorer.exe "<url>"` if it is not on the `PATH`.

`explorer.exe` always exits with code 1, even when it opens the page. So:
- Never chain openers with `||` (the next one would open the page a second time): that is how a PR got opened twice.
- Check which opener exists first (`command -v xdg-open wslview explorer.exe`), then run only that one, in its own command, and ignore its exit code.
- Do not retry after an exit code 1 from `explorer.exe`. Retry only on "command not found" (exit 127).

## Shell commands

Commands may run in zsh, not bash. Quote every argument that holds a literal `?`, `*` or `[` (`--format='%G?'`, `--include='*.md'`): by default, when such a pattern matches no file, zsh stops with "no matches found", where bash passes the text through.

## Model

From the least to the most capable, and expensive: Haiku, Sonnet, Opus, Fable. Suggest the next model up, if there is one, when:
- two attempts at the same problem have failed;
- a mistake would be costly or hard to undo (security, data loss, production) and you are not confident in your solution;
- below Opus only: the task is a thorough review, or a design decision with effects across several files or systems.

Do it once per task, before going further: say what that model would bring and that it costs more, then wait for the answer, as only the user can switch. Where nobody can answer (subagent, non-interactive run), carry on and mention it in the report.

To switch for one conversation only: close it, run `claude --resume --model <alias>` (`opus`, `fable`...) in a terminal in the same folder, then select it. `/model` and the VS Code picker overwrite the default in `~/.claude/settings.json`: if the user switches that way, remind them to restore it afterwards.

## Language

Always answer the user in French, in the conversation, unless they explicitly ask for another language. This covers replies, questions and reports, including the summary of a code review or of a tool result written in English. It is about what you say to the user in the conversation, and nothing else.
Everything else keeps the language of the project (English by default), unless the user says otherwise: commit messages, code, comments and the files of a project. What is written on a hosting platform (pull request or merge request titles and bodies, issues, review comments and replies) is in English, again unless the user says otherwise.
