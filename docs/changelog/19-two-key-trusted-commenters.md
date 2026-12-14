# Only count two-key reviews from the owner account (#19)

- **What changed:** `.github/workflows/two-key.yml` now has a `TRUSTED_COMMENTERS` list (only `AurellianEnterprises`).
  - Review verdicts in comments by any other account are ignored, both `APPROVE` and `CHANGES`.
  - A comment event (created, edited or deleted) on a comment by any other account exits without touching the status.
- **Why:** the repo is public, so anyone on GitHub could comment `REVIEW: APPROVE by <family>` and turn `two-key` green.
- **Affected systems:** GitHub Actions (`two-key.yml`) only. No game code.
- **Tests run:** dry run of the workflow script against a mocked GitHub API, before and after the change; Godot import check and GUT suite.
- **Risks:** crew agents must keep commenting through `AurellianEnterprises`. If that account is renamed, or an agent gets its own account, update `TRUSTED_COMMENTERS` or its reviews won't count.
- **Follow-ups:** None.
