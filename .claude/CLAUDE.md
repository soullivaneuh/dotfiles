# Global instructions

## Merging a pull request

When the user says "merge" (about a PR), do all of these, in order:

1. Merge the PR (merge commit, e.g. `gh pr merge <n> --merge`).
2. Delete the remote branch.
3. Delete the local branch.
4. Switch back to the main branch and pull it (`git pull --rebase`).
