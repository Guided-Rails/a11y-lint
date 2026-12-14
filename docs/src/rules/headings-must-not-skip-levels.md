---
layout: page
title: Headings must not skip levels
permalink: /rules/headings-must-not-skip-levels/
wcag: "1.3.1 Info and Relationships (Level A)"
---

## Why it matters

Screen reader users navigate a page by its headings. They pull up a list of them, or jump from one to the next, and the level of each heading tells them how the page is organized: an `<h3>` is a subsection of the `<h2>` above it. When an `<h2>` is followed by an `<h4>`, that outline has a hole in it. The user can't tell whether a section is missing, whether they skipped past it, or whether the level was picked for its font size.

Heading levels are how a page's structure reaches assistive technology, which is what [WCAG 2.2 Success Criterion 1.3.1 Info and Relationships (Level A)](https://www.w3.org/TR/WCAG22/#info-and-relationships) asks for. WCAG doesn't fail a page for a skipped level on its own, and axe-core files its equivalent check under best practices. It is still one of the most common heading problems, and one of the cheapest to fix.

## How heading levels should be ordered

- Go down one level at a time: `<h2>`, then `<h3>`, then `<h4>`.
- Go back up as far as you like. An `<h4>` followed by an `<h2>` starts a new section, which is fine.
- Pick the level for the structure, and use CSS for the size.

## HeadingLevelSkipped
{:#heading-level-skipped}

Applies to: HTML `<h1>` to `<h6>` elements.

The rule reports a heading that is more than one level below the heading before it **in the same file**. For Phlex, that means in the same method.

The first heading in a file is never reported. A partial that starts at `<h3>` is legitimate, and the heading above it lives in another file where the linter can't see it.

### Bad

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <h2>Billing</h2>
    <h4>Invoices</h4>
  ERB
  phlex: <<~PHLEX,
    h2 { "Billing" }
    h4 { "Invoices" }
  PHLEX
) %>

### Good

Step down one level at a time:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <h2>Billing</h2>
    <h3>Invoices</h3>
  ERB
  phlex: <<~PHLEX,
    h2 { "Billing" }
    h3 { "Invoices" }
  PHLEX
) %>

Moving back up any number of levels is fine:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <h2>Billing</h2>
    <h3>Invoices</h3>
    <h4>March</h4>
    <h2>Team</h2>
  ERB
  phlex: <<~PHLEX,
    h2 { "Billing" }
    h3 { "Invoices" }
    h4 { "March" }
    h2 { "Team" }
  PHLEX
) %>

### Conditionals

Only one branch of an `if`/`else`, `unless`, `case`, or ternary is rendered, so the rule doesn't read the branches one after another. Each branch is compared with the heading before the conditional:

```erb
<h3>Invoices</h3>
<%% if invoices.empty? %>
  <h2>Nothing to pay</h2>
<%% else %>
  <h4>March</h4>
<%% end %>
```

This passes. The `<h4>` follows the `<h3>`, not the `<h2>` in the other branch.

A skip inside a branch is still reported:

```erb
<h2>Billing</h2>
<%% if invoices.any? %>
  <h3>Invoices</h3>
<%% else %>
  <h4>Nothing to pay</h4>
<%% end %>
```

After a conditional, the rule gives the benefit of the doubt. A heading is reported only if it skips a level whichever branch was rendered:

```erb
<h2>Billing</h2>
<%% if invoices.any? %>
  <h3>Invoices</h3>
<%% end %>
<h4>March</h4>
```

This passes, because the `<h4>` is valid when the `<h3>` is rendered. When `invoices` is empty the page goes from `<h2>` to `<h4>`, and the rule won't tell you.

### Phlex equivalent

```ruby
h3 { "Invoices" }
if invoices.empty?
  h2 { "Nothing to pay" }
else
  h4 { "March" }
end
```

Each method in a Phlex view is checked on its own, the same way each ERB file is. A method's first heading is never reported:

```ruby
def view_template
  h1 { "Account" }
  billing
end

def billing
  h3 { "Invoices" } # not reported: the heading above it is in another method
end
```

## What this rule doesn't catch

**Heading structure across files.** This is the big one. A real page is assembled from a layout, a view, and partials or components, and the rule only ever sees one of them at a time. If the layout renders an `<h1>`, a view forgets its `<h2>`, and a partial renders `<h3>`s, the page skips a level and this rule reports nothing, because no single file does.

Catching that needs a check on the rendered page. axe-core's [`heading-order`](https://dequeuniversity.com/rules/axe/4.10/heading-order) rule does exactly this. In a Rails app, the [axe-core gems](https://github.com/dequelabs/axe-core-gems) (`axe-core-capybara`, with `axe-core-rspec` or `axe-core-cucumber`) run it against real pages in your system tests. Use both: this rule for fast feedback on a single file, axe-core for the assembled page.

Other things you still need to verify yourself:

- **Headings rendered between two headings.** `<%%= render "invoices" %>`, `<%%= yield %>`, a Phlex component, or a call to another method may render headings of its own. The rule can't see them and compares the headings on either side as if nothing was in between. If the partial supplies the missing level, the report is a false positive. The only way to silence it is to disable the rule in `.a11y-lint.yml`.
- **Paths through a conditional.** As shown above, a heading after a conditional passes if any branch makes it valid.
- **Loops.** The body of an `each` block is read once, as if it rendered exactly one time. An empty collection can leave a gap the rule doesn't report.
- **Headings built by helpers.** `content_tag(:h2, "Billing")`, `tag.h2("Billing")`, and a Phlex tag chosen at runtime aren't seen as headings. Only literal `<h1>` to `<h6>` elements and Phlex `h1` to `h6` calls are.
- **ARIA headings.** `role="heading"` with `aria-level` isn't checked.
- **Where the outline starts.** A page with no `<h1>`, or with several, passes. So does a file whose first heading is an `<h5>`.
- **ERB the linter can't follow.** If a template's Ruby code can't be parsed on its own, the rule falls back to reading every heading in order, branches included.
