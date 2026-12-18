# Repository verification

```sh
mise trust
mise install
mise run ci
```

GitHub Actions calls the same entry point. It installs Bun dependencies
from the frozen lockfile, validates CUE and naming, lints the workflow,
runs the Quint scenarios, and checks the finite models with TLC. Bun,
CUE, Java, and actionlint versions live in mise. Quint is a pinned Bun
dependency. The first model run can fetch Quint's evaluator and model
checker tooling. The CI job uses read-only repository permissions,
pinned actions, and no model credentials.

## Add the next checks where they can prove something

| When | Add | What a failure should reveal |
| --- | --- | --- |
| First TypeScript and Svelte scaffold | Strict platform-specific type checks, resolved import graph checks, and a production website build | The specific forbidden dependency chain, including a type-only or aliased import. Include deliberate invalid import examples so the rules cannot pass vacuously. |
| First runtime command | A headless conformance runner that feeds Quint traces into the normal command port | The first mismatch in accepted commands, durable facts, or state. Compare model and implementation at the same boundary. |
| First save loader and checkpoint | Valid and invalid historical fixtures, plus seeded command sequences | Replay and checkpoint-tail divergence, stale heads, wrong generation, or duplicate outcomes. Keep a reproducible seed and minimized failure sequence. |
| First durable store or subscription | Fault injection through storage and transport ports | Recovery after a commit without a notice, a duplicate reply, or a disconnect after taking a snapshot. Use one fake clock and explicit delivery order. |
| First playable browser slice | One isolated browser scenario driven by scripted inputs | Whether a player can open the scene, act, submit text, and see or restore the outcome. Preserve a failure trace. |
| First live model or classifier | A separate evaluation task over versioned observations | Action validity, routing accuracy, calibration, abstention, and latency. Use recorded provider responses for ordinary CI. |
| First published build | Provenance for the artifact produced by protected CI | Which workflow and commit produced the artifact. |

The first conformance traces should cover fork and replay, a restored text
opportunity rejecting a stale submission, and recovery of a subscription
after a dropped notification. Compare the reducer projection with the
expected canonical state. Compare game-specific views only at the cursor
they represent. The debugger's JSONL stream can supply a sanitized failure
trace for a new regression fixture.

Keep the repo instructions short and make violations executable where
possible. A model passing TLC establishes properties of that model. A
conformance test connects those properties to implementation behavior.
Use a repository ruleset to require the CI status once GitHub has recorded
a successful run.

## References

- [Repository guidance and mechanical enforcement](https://openai.com/index/harness-engineering/)
- [Architecture fitness functions](https://www.infoq.com/articles/fitness-functions-architecture/)
- [Quint model-based testing and trace validation](https://github.com/quint-co/quint/blob/main/docs/content/docs/model-based-testing.mdx)
- [FoundationDB deterministic fault injection](https://www.foundationdb.org/files/fdb-paper.pdf)
- [Replayable model-based tests in fast-check](https://fast-check.dev/docs/guides/model-based-testing/)
- [Playwright testing practices](https://playwright.dev/docs/best-practices)
- [Agent trace evaluations](https://developers.openai.com/api/docs/guides/agent-evals)
- [GitHub Actions security guidance](https://docs.github.com/en/actions/reference/security/secure-use)
- [GitHub artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)
