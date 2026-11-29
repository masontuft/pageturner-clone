# AGENTS.md

This file is the single source of rules for agents working in this repo. Skills live in `skills/`, one folder per skill, each with a single `SKILL.md`. Do not copy the Skills repo root files here. Do not create or edit skills in the Skills repo without Mason's explicit permission.

## Skills in use

- `coding-style-preferences`: four-space indentation, no shorthand, camelCase variables, PascalCase classes. Swift runs with explicit types, no implicit `any` equivalent.
- `typography-modified-chicago-case`: every UI heading, title, and call to action in Modified Chicago Case.
- `ui-design-foundations`: accessibility floors are the letter of the law. Contrast 4.5:1 for body text, 44 pt minimum targets on iOS, semantic tokens, never raw values.
- `ui-design-mobile`: mobile-first, safe areas, Dynamic Type, support both orientations.
- `project-architecture-file`: architecture file on day one, before features. It lives in `docs/ARCHITECTURE.md`.
- `ai-ledger-handoff`: after each segment of work, append an entry to your own file in `ledger/`, named `<agent>_YYYY-MM-DD.md`, with Changed, Why, Decisions, and Open / next. Read the last 3 days of ledger entries before starting work.

## Style choices

- Base UI style: not picked yet. TODO (Mason): pick conservative, futuristic, or over the top. Do not choose a default.
- Palette: not picked yet. TODO (Mason): pick health, premium, or enterprise from the foundations library. Do not choose a default.
- `ui-design-mobile` applies to every screen.

## Workflow

- Work on a branch off `main`, open a pull request into `main`, never commit directly to `main`.
- Show Mason a short summary before committing, with a code snippet of what changed and why. Mason reviews and merges.
- Every major feature gets a test file. The agent judges what counts as major.
- When you show an update, ask Mason whether he wants to be quizzed on the concepts covered. Do not start the quiz unasked.

## This project

- Swift and SwiftUI, full native. No React Native shell. ARKit, PDFKit, and PencilKit are native-only, and the face tracking stream runs at 60 fps.
- Personal tool. Signed with Mason's paid Apple Developer account and distributed through TestFlight. No public App Store release and no StoreKit unless Mason says otherwise.
- No em-dashes in anything written for Mason: README, docs, code comments, commit messages. Use commas, periods, or colons instead.
