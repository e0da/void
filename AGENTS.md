# Working on Void

Run project commands through mise. Use `mise run check` for contracts and
naming, `mise run model:test` for formal scenarios, and `mise run ci` for
the full local and GitHub verification entry point.

- Start with the [topology](docs/topology.md) and [code layout](docs/code-layout.md).
  Keep game decisions and reducers independent of the website and adapters.
- Use the [naming guide](docs/naming.md) and [CUE vocabulary](architecture/vocabulary.cue)
  when introducing a resource, command, or event.
- For state, concurrency, and replay changes, consult the [Quint models](docs/formal-models.md).
  Preserve useful counterexamples as reproducible scenarios.
- See [verification](docs/verification.md) for current checks and the conditions
  for adding implementation conformance, browser tests, and live model evals.
