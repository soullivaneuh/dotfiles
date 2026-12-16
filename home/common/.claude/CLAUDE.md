# Global instructions

## Merging a pull request

When the user says "merge" (about a PR), do all of these, in order:

1. Merge the PR (merge commit, e.g. `gh pr merge <n> --merge`).
2. Delete the remote branch.
3. Delete the local branch.
4. Switch back to the main branch and pull it (`git pull --rebase`).

## Opening a URL in the browser

Open every pull request you create in the user's browser **exactly once**, and still give the link in the reply. Use the usual opener first (`gh pr view --web`, `xdg-open <url>`).

On WSL, if no opener is available (no `xdg-open`/`wslview`), fall back to the Windows one: `explorer.exe "<url>"`, or `/mnt/c/windows/explorer.exe "<url>"` if it is not on the `PATH`.

`explorer.exe` always exits with code 1, even when it opens the page. So:
- Never chain openers with `||` (the next one would open the page a second time): that is how a PR got opened twice.
- Check which opener exists first (`command -v xdg-open wslview explorer.exe`), then run only that one, in its own command, and ignore its exit code.
- Do not retry after an exit code 1 from `explorer.exe`. Retry only on "command not found" (exit 127).

## Language

Always answer the user in French, unless they explicitly ask for another language. This covers replies, questions and reports, including the summary of a code review or of a tool result written in English.
Commit messages, pull request titles and bodies, code, comments and the files of a project keep the language of that project (English by default), unless the user says otherwise.
