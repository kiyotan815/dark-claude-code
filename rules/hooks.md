# Hooks System

Prefer the built-in Bash sandbox and `permissions.allow` / `deny` rules over
custom hooks for access control. Add a hook only for a deterministic,
project-specific check (lint on save, schema regeneration). The kit's opt-in
`hooks/check-sensitive-paths.sh` is a tripwire, not the enforcement; its
install steps and known gaps are in the dark-claude-code README.

`Read` / `Edit` deny rules cover the file tools, `cat` / `head` / `tail` /
`sed` / `tee`, and redirections in Bash. They do not cover commands that
read files without naming them (`grep -r`) or node / python scripts that open
files themselves; the Bash sandbox is the enforcement for that. The kit's
settings template does not enable the sandbox: turn it on with `/sandbox`.

## Auto-Accept Permissions

- Enable acceptEdits only for trusted, well-defined plans
- Never use the dangerously-skip-permissions flag; prefer scoped
  `permissions.allow` rules
