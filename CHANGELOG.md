# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- `HeadingLevelSkipped` rule: reports a heading that is more than one level below the previous heading in the same file, such as an `<h2>` followed by an `<h4>` (WCAG 1.3.1). The file's first heading is never reported, and moving back up any number of levels is fine. Headings in separate `if`/`else`, `unless`, `case`, and ternary branches are not read one after another: each branch is compared with the heading before the conditional, and a heading after the conditional is reported only if it skips a level whichever branch was rendered. In Phlex views each method is checked on its own. Enabled by default; disable with `HeadingLevelSkipped: { Enabled: false }`. Heading structure across layouts, views, and partials is out of scope and needs a rendered-page check such as axe-core's `heading-order`
- `FileRule`, a base class for rules that need to see a whole file rather than one node. `ErbRunner` and `PhlexRunner` accept `FileRule` subclasses alongside `NodeRule` subclasses

### Removed

- **Breaking:** Slim support has been dropped. `.slim` files are no longer discovered or linted, and `SlimRunner`, `SlimNode`, and `SlimLoadError` have been removed along with the `slim` development dependency. a11y-lint now targets ERB and Phlex only

## [0.15.0] - 2026-05-06

### Changed

- **Breaking:** `.a11y-lint.yml`'s `hidden_wrapper_classes` key is now `inaccessible_wrapper_classes`. Behavior is unchanged. The rename brings the key into line with the new `accessible_wrapper_classes` (below). Projects with `hidden_wrapper_classes` in their config need to rename it

### Added

- `.a11y-lint.yml` now supports a top-level `accessible_wrapper_classes` list. Inside Phlex `a`/`button` tags whose direct child has a matching class, `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` treat ambiguous bare calls — receiverless calls whose name matches an HTML tag, with no arguments and no block — as text-emitting method calls rather than empty HTML elements. Fixes false positives on the `span(class: "sr-only") { label }` pattern, where `label` is an instance method that parses as a `Prism::CallNode` indistinguishable from the `<label>` HTML tag. Opt-in; default is no special handling. Distinct from `inaccessible_wrapper_classes` (which excludes the wrapper from the parent's accessible name); a wrapper-class list member here stays in the parent's children with `text_content?` set to true. No-op in the Slim and ERB pipelines, which have no analogous ambiguity

## [0.14.2] - 2026-05-05

### Fixed

- `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` no longer report Phlex `a`/`button` tags that use the nested-hash shorthand for `aria-label` (e.g. `aria: { label: "..." }`). `PhlexNode` now flattens nested kwarg hashes the way Phlex does at render time (`aria: { label: "x" }` → `aria-label="x"`, `data: { controller: "y" }` → `data-controller="y"`), so every Phlex tag rule benefits
- `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` no longer report Phlex `a`/`button` tags whose accessible name comes from the block's auto-emitted return value. Phlex renders the block's last expression when it's a string-like value, and `PhlexRunner` now recognizes string literals (`{ "Clear all" }`, `{ "Hi #{name}" }`), method calls with a receiver (`{ account.email }`, `{ tab[:text] }`), lowercase receiverless calls (`{ external_url }`, `{ add_label }`), method-parameter / local-variable reads, and ternary / `if` / `unless` expressions whose branches resolve to text. Capitalized component calls (`{ Pencil(...) }`) and blank string literals are still treated as having no accessible name
- `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` no longer report Phlex `a`/`button` tags that forward a block argument (`a(href:, &block)`, `button(type: "submit", &block)`) inside a wrapper method. The accessible name is supplied by the caller's block, which can't be resolved from the tag call site, so forwarded blocks are now trusted by default
- `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` no longer report Phlex `a`/`button` tags whose accessible name is passed as a positional argument (`a("Click me", href: "/x")`, `button("Submit", type: :submit)`). Phlex's tag API renders the first positional argument as text content, and `PhlexRunner` now applies the same recognizer used for block content to the positional arg — string literals, interpolated strings, method calls (with or without a receiver), `t`/`translate` and other phlex-rails value helpers, and local variable / method-parameter reads. Empty/whitespace strings and capitalized component calls (`a(Pencil(...), href: ...)`) are still reported

## [0.14.1] - 2026-05-03

### Fixed

- `AnchorMissingAccessibleName` and `ButtonMissingAccessibleName` no longer report Phlex `a`/`button` tags whose accessible text comes from a phlex-rails value helper (`t`, `translate`, `l`, `localize`, `pluralize`, `truncate`, the `number_to_*` / `number_with_*` helpers, `highlight`, `excerpt`) or Phlex's built-in `text`. Previously only `plain` was recognized

## [0.14.0] - 2026-04-28

### Changed

- **Breaking:** `SimpleFormSelectMissingAccessibleName` is now `SimpleFormInputMissingAccessibleName` and flags any Simple Form `form.input` with `label: false`/`label: ""` that has no `aria-label` or `aria-labelledby` in `input_html`, regardless of input type (WCAG 4.1.2). `as: :hidden` is skipped. Projects that pinned the rule by name in `.a11y-lint.yml` need to update the key

## [0.13.0] - 2026-04-28

### Added

- `SimpleFormSelectMissingAccessibleName` rule: detects Simple Form `form.input` calls rendering a select (via `collection:` or `as: :select`) with `label: false`/`label: ""` and no `aria-label` or `aria-labelledby` in `input_html` (WCAG 4.1.2). Slim and ERB only; no-op in Phlex by design

## [0.12.0] - 2026-04-27

### Added

- `.a11y-lint.yml` now supports a top-level `hidden_wrapper_classes` list; content inside elements whose class matches is treated as hidden from assistive technology when the four accessible-name rules (`AnchorMissingAccessibleName`, `ButtonMissingAccessibleName`, `LinkToMissingAccessibleName`, `ButtonTagMissingAccessibleName`) determine whether a button/link has an accessible name. Opt-in; default is no filtering

## [0.11.0] - 2026-04-21

### Added

- `AreaMissingAlt` rule: detects `<area>` tags without `alt` attributes (WCAG 1.1.1)
- `InputImageMissingAlt` rule: detects `<input type="image">` tags without `alt` attributes (WCAG 1.1.1)
- `ImageSubmitTagMissingAlt` rule: detects `image_submit_tag` calls without an `alt` option (WCAG 1.1.1)
- `InputMissingAutocomplete` rule: detects `<input>` elements without an `autocomplete` attribute (WCAG 1.3.5)
- `AnchorMissingAccessibleName` rule: detects `<a>` elements without text content, `aria-label`, or a child image with `alt` (WCAG 4.1.2)
- `ButtonMissingAccessibleName` rule: detects `<button>` elements without text content, `aria-label`, or a child image with `alt` (WCAG 4.1.2)

### Changed

- **Breaking:** Split `MissingAccessibleName` into `LinkToMissingAccessibleName` (for `link_to`/`external_link_to`) and `ButtonTagMissingAccessibleName` (for `button_tag`) to follow one-rule-per-helper convention
- **Breaking:** Rename `A11y::Lint::Rule` to `A11y::Lint::NodeRule`. Custom rules that subclass the base class must update the parent class name
- Auto-require all rule files instead of listing them individually
- Node attribute storage now preserves string values, enabling rules to check attribute values (not just existence)

### Fixed

- `LinkToMissingAccessibleName` / `ButtonTagMissingAccessibleName`: no longer flag `link_to`/`button_tag` blocks containing an `image_tag` with a non-empty `alt` option

## [0.10.0] - 2026-04-15

### Changed

- Introduce `A11y::Lint::CallNode` wrapper so rules express accessibility logic, not AST traversal
- Expose Prism `CallNode` from `SlimNode` and `ErbNode` via the new `RubyCode` parser
- Expose Prism `CallNode` from `PhlexNode` instead of converting to string
- Extract Phlex HTML tag constants into `PhlexTags` module

## [0.9.0] - 2026-04-15

### Changed

- **Breaking:** Require Ruby >= 3.3.0 (was 3.1.0). Prism ships with Ruby 3.3+ as a bundled gem
- **Breaking:** `slim` is now an optional dependency. Add `gem "slim"` to your Gemfile if you lint `.slim` files. A `SlimLoadError` is raised with a helpful message if the gem is missing
- `prism` is no longer a declared dependency (bundled with Ruby 3.3+)
- Replace Ripper with Prism for Ruby code parsing in `ImageTagMissingAlt` and `MissingAccessibleName` rules
- Custom error classes are now defined in `lib/a11y/lint/errors.rb`

### Fixed

- `MissingAccessibleName`: fix false positive when block contains visible text or HTML tags (e.g. `link_to do` with a `span` or plain text inside)
- Add `block_body_codes` and `block_has_text_children?` to all three node types (Slim, ERB, Phlex) so block content inspection works across all pipelines

## [0.8.0] - 2026-04-14

### Added

- Phlex view support: scans `.rb` files containing Phlex components
  - Detects Phlex files by the presence of a `def view_template` method
  - All existing rules (`ImgMissingAlt`, `ImageTagMissingAlt`, `ListInvalidChildren`, `MissingAccessibleName`) work with Phlex views
  - CLI automatically discovers `.rb` files when scanning directories

### Changed

- **Breaking:** `Node` has been renamed to `SlimNode` for consistency with `ErbNode` and `PhlexNode`

### Dependencies

- Added `prism` gem for Ruby AST parsing

## [0.7.2] - 2026-04-13

### Fixed

- ERB runner: skip phantom elements created when Nokogiri interprets text-mentioned HTML tags as real elements

## [0.7.1] - 2026-04-13

### Fixed

- Slim runner: correct line numbers in templates with multiline backslash continuations

## [0.7.0] - 2026-04-13

### Added

- `ListInvalidChildren` rule: detects invalid direct children of `<ul>` and `<ol>` elements (WCAG 1.3.1)
- `MissingAccessibleName` rule: consolidates `LinkMissingAccessibleName` into a single rule covering `link_to`, `external_link_to`, and `button_tag`
- Per-rule configuration via `.a11y-lint.yml` file: enable or disable individual rules
  - Place `.a11y-lint.yml` in the project root for automatic detection
  - Use `--config PATH` to specify a custom configuration file path

### Removed

- `LinkMissingAccessibleName` rule: replaced by `MissingAccessibleName`

## [0.6.0] - 2026-03-31

### Added

- `LinkMissingAccessibleName` rule: detect block-style `link_to` calls missing an `aria-label`

## [0.5.1] - 2026-03-31

### Fixed

- `LinkMissingAccessibleName` rule: detect multiline method calls with trailing commas

## [0.5.0] - 2026-03-31

### Added

- `LinkMissingAccessibleName` rule: detects `<a>` tags without accessible text content

## [0.4.0] - 2026-03-27

### Added

- ERB template support: scans `.erb` files using Nokogiri for HTML parsing
  - Both `ImgMissingAlt` and `ImageTagMissingAlt` rules now work on ERB templates
  - CLI automatically detects and routes `.slim` and `.erb` files to the appropriate runner

### Changed

- **Breaking:** `Runner` has been renamed to `SlimRunner`

## [0.3.1] - 2026-03-27

### Fixed

- `ImageTagMissingAlt` rule: detect `image_tag` nested inside `link_to` and other helper calls

## [0.3.0] - 2026-03-27

### Added

- `ImageTagMissingAlt` rule: detects `image_tag` calls without an `alt` option

## [0.2.0] - 2026-03-27

### Added

- Command-line interface (`exe/a11y-lint`) for running the linter from the terminal
  - Accepts file paths and directories as arguments
  - Recursively scans for `.slim` files when given a directory (defaults to current directory)
  - Supports `--version` and `--help` flags

## [0.1.0] - 2026-03-27

### Added

- AST-based Slim template linter
- `ImgMissingAlt` rule: detects `img` tags without `alt` attributes
