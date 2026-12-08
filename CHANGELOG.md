# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Prototype lifecycle tier (decision `dl-20261208T183615-58ef`): a skill may enter the prototype tier at creation, opting out of the eval discipline. `scripts/lifecycle.sh` carries the whole mechanics — `status`, `bump` (every commit that touches a prototype skill increments its build number), and `promote` (operator-only, clears the counter, no expiry, no auto-demotion). Past 100 builds, `status` prints `PROTOTYPE NUDGE` for the invoking agent to surface
- `--tier prototype` handling in `generate.sh`: the spec phase emits prototype-creation instructions (frontmatter `mode: prototype`, `build: 1`, a body contract linking the lifecycle script, no next phase); the eval phase skips behavioral and adversarial dispatch and defers to `lifecycle.sh status`
- "Lifecycle: the prototype tier" section in `SKILL.md` as the single documented home; the complexity-tiers table gains a Prototype row; the skill description names the tier for discovery
- `tests/test-lifecycle.sh` — 37 acceptance tests for the counter: a build at 101 nudges, 99 and 100 do not, bump increments and initializes, promotion clears mode and build, malformed frontmatter and non-prototype misuse fail loudly
- Script acceptance tests AC51–AC56 in `tests/test-generate.sh` for `--tier prototype` routing
- `assert_sh` field to behavioral, adversarial, and smoke test JSON templates for code-based pre-grading
- Step 2.5 (shell assertions) to eval phase — runs before LLM grader dispatch
- Track 0 (code-based assertions) to eval grading workflow
- `code_based` field to `.eval-results.json` format
- `--repeat N` flag to `generate.sh` for statistical evaluation
- `pass@k` and `pass^k` metrics in eval output when `--repeat > 1`
- `--tier` flag as alias for `--diff-scope`
- `suite-meta.json` template with capability/regression graduation state
- Graduation rules and lifecycle documentation in `references/eval/phase.md`
- Suite lifecycle check in eval phase output
- Input validation for `--repeat` flag (rejects non-numeric, negative, and zero values)
- Behavioral tests beh-011 through beh-013 (assert_sh, repeat-N, suite graduation)
- Adversarial tests adv-004 through adv-006 (assert_sh fabrication, assertion skipping, auto-graduation)
- Smoke tests smk-005 through smk-007 (template validation, suite-meta format, repeat validation)
- Script acceptance tests AC41 through AC50 (assert_sh, code_based, --repeat, suite-meta)

### Changed
- Improved `.eval-results.json` format to include `code_based` section
- Updated `references/improve/phase.md` to mention code_based failures and pass@k/pass^k
- Updated `SKILL.md` design principles to mention code-based pre-grading
- Annotated `docs/musings/enhancing-skills-eval.md` with criticmarkup corrections

### Fixed
- `scripts/lifecycle.sh` is executable (mode `100755`). Every documented invocation is the bare form, but the file was committed `100644`, so `lifecycle.sh status` died with "permission denied"; `tests/test-lifecycle.sh` gains AC0, which runs the documented bare invocation and fails when the script cannot execute, closing the gap that let 37 `bash "$SCRIPT"` tests pass