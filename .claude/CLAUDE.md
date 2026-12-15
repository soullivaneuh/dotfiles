# Global instructions

## Merging a pull request

When the user says "merge" (about a PR), do all of these, in order:

1. Merge the PR (merge commit, e.g. `gh pr merge <n> --merge`).
2. Delete the remote branch.
3. Delete the local branch.
4. Switch back to the main branch and pull it (`git pull --rebase`).

## Opening a URL in the browser

Open every pull request you create in the user's browser, and still give the link in the reply. Use the usual opener first (`gh pr view --web`, `xdg-open <url>`).

On WSL, if no opener is available (no `xdg-open`/`wslview`), fall back to the Windows one: `explorer.exe "<url>"`, or `/mnt/c/windows/explorer.exe "<url>"` if it is not on the `PATH`. Its exit code 1 is normal.
