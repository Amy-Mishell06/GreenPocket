---
name: conventional-commits
description: >-
  Enforces the Conventional Commits 1.0.0 standard for GreenPocket. Use this
  skill whenever staging changes, drafting commit messages, creating git
  commits, splitting pending changes into atomic commits, or reviewing commit
  history.
---

# Conventional Commits — GreenPocket

Follow the **Conventional Commits 1.0.0** specification for every commit in this repository so history stays clean, searchable, and aligned with the project's ADRs and feature-first architecture.

## Commit Format

```text
<type>(<scope>): <description>

[optional body]

[optional footer(s)]
```

### Formatting Rules
1. **`<type>`**: Required, lowercase, chosen from the allowed types below.
2. **`(<scope>)`**: Recommended, lowercase hyphenated, chosen from the project scopes below.
3. **`: <description>`**: Required, **MUST be written in Spanish** using imperative/infinitive mood (e.g., `agregar`, `corregir`, `crear`, `configurar`, `implementar`), lowercase first word after the colon, **no trailing period**, maximum **72 characters** for the entire header line. Any optional body text MUST also be written in Spanish, while keeping standard English Conventional Commits `<type>` tokens (`feat`, `fix`, `docs`, `chore`, `build`, etc.).
4. **Breaking changes**: Append `!` before `:` (e.g., `refactor(database)!: ...`) and/or include a `BREAKING CHANGE: <details>` footer.
5. **ADR references**: Reference relevant ADRs in the body or footer when applicable (e.g., `Refs: ADR-002`).

## Allowed Types

| Type | When to use |
| :--- | :--- |
| `feat` | New user-facing feature or domain capability |
| `fix` | Bug fix |
| `docs` | Documentation only (`docs/`, `README.md`, comments) |
| `style` | Formatting, whitespace, lint cleanup without logic changes |
| `refactor` | Code restructuring that neither fixes a bug nor adds a feature |
| `perf` | Performance improvement |
| `test` | Adding or updating unit/widget/integration tests |
| `build` | Build system, Flutter/Android/iOS config, or dependency changes (`pubspec.yaml`) |
| `ci` | CI/CD pipelines and workflows |
| `chore` | Scaffolding, `.gitignore`, `.gitkeep`, tooling, or maintenance tasks |
| `revert` | Reverting a previous commit |

## GreenPocket Scopes

- `traffic-engine` — Dynamic traffic light, compensation engine, green cushion, What-if simulator
- `expenses` — Quick expense input, history, ML Kit OCR, CSV/PDF export
- `cycle-plan` — Budget cycle setup, fixed expenses, savings missions
- `core` — Shared constants, theme, utilities, base contracts
- `database` — Drift SQLite schema, tables, DAOs, migrations (ADR-001)
- `sync` — Supabase client, connectivity monitor, `SyncWorker` (ADR-001)
- `rive` — Rive/Lottie animation assets and state-machine bindings (ADR-004)
- `theme` — `AppColors`, `AppTheme`, glassmorphic styling
- `deps` — `pubspec.yaml` and `pubspec.lock` updates
- `docs` — Architecture docs, ADRs, vision docs, `README.md`
- `agents` — `.agents/` skills, plugins, and MCP configuration
- `architecture` — Folder skeleton and Clean Architecture boundaries (ADR-002)
- `repo` — Repository-wide config (`.gitignore`, `analysis_options.yaml`)

## Workflow Before Committing

1. **Inspect working tree**: Run `git status --short` and `git diff` to understand all modified and untracked files.
2. **Verify `.gitignore`**: Ensure build artifacts (`.dart_tool/`, `build/`, `.idea/`), secrets (`.env`), and temporary files are NOT staged.
3. **Keep commits atomic**: Never lump unrelated changes into one massive commit. Separate:
   - Flutter project bootstrap (`build`/`chore`)
   - Clean Architecture folder skeleton (`chore(architecture)`)
   - Documentation (`docs`)
   - Agent/MCP/skill config (`chore(agents)`)
   - Feature code + its tests (`feat(...)` / `test(...)`)
4. **Run checks on Dart changes**: Before committing Dart code, verify `analyze_files` reports 0 errors and `flutter test` passes.
5. **Validate header**: Confirm the header matches:
   `^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9-]+\))?!?: .{1,72}$`
6. **Verify after committing**: Run `git log -n 5 --oneline` and `git status --short`.

## Examples for GreenPocket

```text
build(repo): inicializar proyecto flutter con dependencia provider
chore(architecture): crear estructura de carpetas clean architecture
docs(architecture): agregar documentos de visión, ADRs y arquitectura
chore(agents): configurar mcp rive/dart y skill de commits en español
feat(traffic-engine): implementar casos de uso de semáforo y compensación
test(traffic-engine): agregar pruebas unitarias del colchón verde y what-if
feat(rive): vincular máquina de estados del semáforo con TrafficEngineProvider
```
