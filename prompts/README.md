# Prompt Management (`prompts/`)

Kuroko manages reusable agent prompts and generated asset briefs as versioned Markdown and text files inside the repository, inspired by `pstack`'s intent-based orchestration and prompt provenance conventions.

## Layout

```text
prompts/
├── README.md                      # Structure and authoring rules
└── playbooks/
    ├── stealth-change.md          # Modifying NSPanel stealth / OBS capture behavior
    └── release-check.md           # Pre-release verification, changelog, and README sync
```

Generated media prompts live alongside their outputs:
- `assets/kuroko_hero.jpg` -> [`assets/kuroko_hero.prompt.txt`](../assets/kuroko_hero.prompt.txt)

## Authoring Rules

Every playbook under `prompts/playbooks/` follows a compact **4-part contract**:

1. **Goal**: One sentence stating the observable outcome.
2. **Read First**: Minimum canonical files (`CONTEXT.md`, `AGENTS.md`, target source) the agent must read before editing.
3. **Constraints**: Non-negotiable invariants that must not regress.
4. **Done Check**: Exact shell commands and pass criteria required before declaring completion.

Keep playbooks short and declarative. If a rule applies to every task in the repository, put it in [AGENTS.md](../AGENTS.md) instead of duplicating it across playbooks.
