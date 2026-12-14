# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

a11y-lint is a Ruby gem (v0.1.0) for accessibility linting. It uses the `A11y::Lint` module namespace. Requires Ruby >= 3.3.0.

## Commands

- **Install dependencies:** `bin/setup` or `bundle install`
- **Run all checks (tests + linting):** `bundle exec rake`
- **Run tests only:** `bundle exec rake test`
- **Run a single test file:** `bundle exec ruby -Ilib:test test/a11y/test_lint.rb`
- **Run a single test by name:** `bundle exec ruby -Ilib:test test/a11y/test_lint.rb -n test_name`
- **Run linter:** `bundle exec rake rubocop`
- **Run a11y-lint on files:** `bundle exec a11y-lint [file_or_directory ...]`
- **Interactive console with gem loaded:** `bin/console`
- **Build API docs / validate YARD tags:** `bundle exec yard`

## Architecture

- **CLI:** `lib/a11y/lint/cli.rb` — command-line interface; executable at `exe/a11y-lint`; routes `.erb` files to `ErbRunner` and `.rb` files to `PhlexRunner`
- **Entry point:** `lib/a11y/lint.rb` — defines the `A11y::Lint` module and `A11y::Lint::Error` exception
- **ERB pipeline:** `ErbRunner` parses ERB templates via Nokogiri; `ErbNode` wraps Nokogiri nodes and extracted `<%= %>` Ruby code
- **Phlex pipeline:** `PhlexRunner` parses Phlex view classes via Prism; `PhlexNode` wraps Prism AST call nodes; detects Phlex files by the presence of `def view_template`
- **Ruby code parsing:** `RubyCode` (`lib/a11y/lint/ruby_code.rb`) — parses a Ruby code string once with Prism and exposes the resulting `CallNode`; used by `ErbNode` so rules work against a parsed AST instead of re-parsing strings
- **Configuration:** `lib/a11y/lint/configuration.rb` — loads `.a11y-lint.yml` to enable/disable individual rules; searches upward from the target path
- **Rules:** `lib/a11y/lint/rules/` — organized by WCAG principle (`perceivable/`, `operable/`, `understandable/`, `robust/`); most rules subclass `NodeRule` and implement `check(node)` against the shared node interface (`tag_name`, `attribute?`, `attributes`, `call_node`, `line`)
- **File-level rules:** `FileRule` (`lib/a11y/lint/file_rule.rb`) is the base class for rules that need a whole file, e.g. `HeadingLevelSkipped`. A file rule gets the file's scopes (one per ERB template, one per Phlex method); a scope is the elements in document order with a `Branches` wherever the template branches. `SequenceBuilder` builds scopes from a Prism AST for both pipelines; `ErbRunner::MarkedHtml` and `ErbRunner::ScopeBuilder` first turn an ERB template into Ruby it can parse
- **Version:** `lib/a11y/lint/version.rb`
- **Type signatures (RBS):** `sig/a11y/lint.rbs`
- **Tests:** `test/` directory using Minitest; test helper at `test/test_helper.rb`
- **Dummy app:** `test/fixtures/dummy_app/` — a fixture app with ERB/Phlex templates for end-to-end smoke testing before releases (`bundle exec a11y-lint test/fixtures/dummy_app`)
- **Documentation site:** `docs/` — Bridgetown site deployed to https://a11y-lint.guidedrails.com via `.github/workflows/docs.yml` on push to `main`. Has its own `Gemfile`, `package.json`, and Ruby version, and is excluded from the gem's RuboCop config. Rule reference pages live in `docs/src/rules/` (one page per WCAG concept; individual rule classes are anchor sections, e.g. `/rules/images-need-alt-text/#img-missing-alt`). Run locally with `cd docs && bin/bridgetown start`.

## Rule Scoping Convention

Each rule targets **one element or helper**, unless multiple elements share identical check logic (e.g., `<ul>` and `<ol>` in `ListInvalidChildren`).

- **HTML element rules** are named after the element: `ImgMissingAlt`, `AreaMissingAlt`, `AnchorMissingAccessibleName`
- **Rails helper rules** are named after the helper: `ImageTagMissingAlt`, `LinkToMissingAccessibleName`
- HTML/helper pairs mirror each other (e.g., `ImgMissingAlt` / `ImageTagMissingAlt`)

Do not bundle unrelated elements or helpers into a single rule just because they share a WCAG criterion.

## Documentation

Code comments follow [YARD](https://yardoc.org) conventions. `lib/a11y/lint/ruby_code.rb` is the reference example.

- **Class and module comments** stay plain prose.
- **Methods** get `@param` and `@return` tags where the type isn't obvious from the name — especially where a raw `Prism::CallNode` could be mistaken for the gem's `CallNode` wrapper, or where a return can be `nil`. Obvious methods need no comment at all.
- Once a method has a doc comment, tag it completely: every parameter, plus `@return` (including `[Boolean]` on predicates and `[void]` when the result is unused).
- Put the prose description first, then a blank `#` line, then the tags. Say when and why a value is `nil` in the tag's description (`@return [CallNode, nil] nil if the code has no method call`).
- Indent example code two spaces past the `#`, with blank `#` lines around it.

`bundle exec yard` builds the docs into `doc/` (git-ignored) and fails on malformed tags, such as a `@param` naming a parameter that doesn't exist. `.yardopts` includes private methods, since most of the gem is internal API.

## Code Style

RuboCop is configured in `.rubocop.yml`:
- Target Ruby version: 3.3
- Enforces double quotes for strings
