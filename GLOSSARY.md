# Glossary

**Provider**: An AI coding agent whose plan quota the plugin reports on: Claude, Codex, or Grok Build (formerly Cursor). One account per provider.

**Plan quota**: The usage allowance granted by a provider's subscription plan, measured within a quota window. Distinct from *spend* (money or tokens against a self-set budget) and *session context* (how full one conversation's context window is), neither of which the plugin reports.

**Quota window**: A period over which a plan quota is measured and after which it resets (e.g. a rolling 5-hour window, a weekly window, a monthly billing cycle). A provider may have several concurrent windows.

**Usage**: The fraction of a quota window's plan quota consumed so far.

**Reset**: The moment a quota window's usage returns to zero.

**Usage bar**: The status-line rendering of one quota window's usage, together with time until reset: the whole piece for one provider (provider label, window label, progress bar, percentage, countdown), not only its cells.

**Progress bar**: The row of filled and empty cells (`▰▰▰▱▱`) inside a usage bar that draws usage as a proportion. Part of a usage bar, not a synonym for it.

**Usage snapshot**: One provider's usage across all its quota windows as read at a single moment, together with when it was read and whether the reading succeeded. Usage bars are always drawn from a usage snapshot, never from a provider directly.

**Window label**: The short name of a quota window, derived from its length and, for model-scoped windows, the model (e.g. `5h`, `wk`, `mo`, `wk-opus`), so the same window kind has the same name across providers. Used both on the usage bar and when choosing which window a usage bar shows.

**Snapshot status**: Whether a usage snapshot's reading succeeded, and if not, why: `ok`; `signed_out` (the provider no longer accepts the user's sign-in); `missing_dep` (something the reader needs isn't available on this machine); `bad_shape` (the provider answered in a form the plugin doesn't understand); `no_quota` (the user's plan includes no plan quota); `error` (a transient failure expected to clear by itself). A failed reading keeps the last good usage alongside its status, except `no_quota`, which clears it.

**Stale**: A usage snapshot whose last good reading is too old to trust. Staleness is judged at the moment of drawing, not recorded in the snapshot.

**Pending**: A provider for which no usage snapshot exists yet.

**Marker**: The short sign a usage bar shows when a reading isn't plainly good: `!login`, `!deps`, `!format`, `!plan` or `!error` for a failed snapshot status (in place of usage), `!jq` when the plugin can't run at all, `~` before the usage of a stale reading, and `…` for a pending provider.

**Rotation**: Showing one provider's usage bar at a time in a single slot, cycling through the enabled providers in turn. Opt-in; the default shows every enabled provider side by side.

**Focus**: The provider whose AI agent is running in the active tmux pane. Opt-in, independent of rotation: when on, the focused provider is shown alone, taking precedence over both the side-by-side view and rotation; with no agent in the pane, or one whose provider isn't enabled, the usual view returns.

**Step**: How much of a usage bar is shown at the current terminal width, from full (every part) down to the provider label alone. All shown providers are drawn at the same step.
