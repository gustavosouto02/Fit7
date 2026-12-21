# /gardener

A Claude Code skill that deslops a codebase. It finds the mistakes coding agents keep repeating, pulls each one out, and adds a check (a lint rule, a type, a test) so the next agent gets an error instead of copying the mistake again.

It is built on Lauren Tan's idea of a codebase gardener and her principle: trust the test, not the agent.

## Use it

Copy this folder into your project's `.claude/skills/`, then type `/gardener`, or `/gardener src/billing` for one part of the code.

## What it does

1. Reads recent changes and finds the weeds: comments everywhere, a rule the code breaks, a second copy of a function that already exists.
2. Keeps one way for each and deletes the rest.
3. Adds a check for each that fails if it grows back, with an error that names what to use instead.
4. Opens one small pull request per weed, and never merges without you.

## Sources

- Lauren Tan introducing samwise, the codebase gardener: https://x.com/poteto/status/2129302748898484386
- Her talk, "All Code Is Slop (Except Mine)": https://www.youtube.com/watch?v=O_zcc6Xl12g
- Her `/correct` skill in pstack: https://github.com/cursor/plugins/blob/main/pstack/skills/correct/SKILL.md
