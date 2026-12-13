# Review checklist

You are reviewing another model family's work. Be skeptical: the author may have claimed
something its code doesn't do. Check the code, not the description.

1. **Read the issue first.** Does the PR do what the issue asked — no less, no more?
2. **Check every claim.** For each bullet under "What changed", find it in the diff
   (`gh pr diff <number>`). Anything claimed but missing → CHANGES.
3. **Look for hidden changes.** Anything in the diff that the description doesn't mention → ask why.
   Any edit to workflows, AGENTS.md, CLAUDE.md, docs/agents/ without the `process-change`
   label → CHANGES.
4. **Tests.** Were tests added or updated for changed behavior? Were any tests deleted, skipped or
   weakened? Check out the branch and run the build and tests yourself:
   `gh pr checkout <number>`, then the commands in AGENTS.md "Build and test".
5. **Correctness.** Edge cases (empty input, nulls, off-by-one), error handling, obvious bugs.
6. **Simplicity.** Is there a much simpler way? Unneeded abstractions?
7. **Safety.** No secrets, no new network calls or dependencies without a reason in the PR.

Write your review as one comment:
- Short summary of what you checked and how (commands you ran).
- Numbered list of problems, each with file and line, most serious first.
- End with exactly one line: `REVIEW: APPROVE by <your-family>` or `REVIEW: CHANGES by <your-family>`.

Approve only if you'd be comfortable with it merging right now. Small style nits alone are not a reason for CHANGES.
