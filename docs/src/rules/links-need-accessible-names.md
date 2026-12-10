---
layout: page
title: Links need accessible names
permalink: /rules/links-need-accessible-names/
wcag: "4.1.2 Name, Role, Value (Level A)"
---

## Why it matters

A link with no accessible name is announced as just "link". Some screen readers fall back to reading the URL aloud instead, which is rarely better. Either way the user can't tell where the link goes without following it. Screen reader users often navigate by pulling up a list of every link on the page; an unnamed link is a blank row in that list. Voice control users can't activate it by speaking its name, because it has none.

The usual cause is an icon-only link: a logo, a social media icon, a pencil or trash glyph. Sighted users read the picture. Assistive tech has nothing to read.

These rules cover the [WCAG 2.2 Success Criterion 4.1.2 Name, Role, Value (Level A)](https://www.w3.org/TR/WCAG22/#name-role-value). A link with a name that doesn't describe its destination is a separate failure, of [2.4.4 Link Purpose (In Context)](https://www.w3.org/TR/WCAG22/#link-purpose-in-context), which a linter can't judge.

## How links get an accessible name

A link's name comes from its content. In order of preference:

1. **Visible text.** It helps everyone, it translates, and it's what voice control users will say.
2. **The `alt` of an image inside the link.** When an image is the link's only content, its `alt` becomes the link's name, so it should describe the **destination**, not the picture. See [Functional images](/rules/images-need-alt-text/#functional-images-image-as-link-or-button).
3. **Visually hidden text**, such as a `<span class="sr-only">` next to an icon.
4. **`aria-label` on the link.** Use it when the link has no content that can carry a name, which is the normal case for inline SVG and icon-font icons.

### Image-only links and empty alt

`alt=""` tells assistive tech to skip an image. That's correct for an image sitting next to visible link text, where the text already names the link (see [Image inside a link with visible text](/rules/images-need-alt-text/#image-inside-a-link-with-visible-text)). It's wrong when the image is the link's *only* content: the image is skipped, nothing else is left, and the link has no accessible name.

```erb
<%%# No accessible name: the only content is an image marked decorative %>
<%%= link_to root_path do %>
  <%%= image_tag "logo.svg", alt: "" %>
<%% end %>
```

Both rules on this page report this. Fix it by giving the image an `alt` that describes the destination, by adding visible text, or by putting `aria-label` on the link.

## LinkToMissingAccessibleName
{:#link-to-missing-accessible-name}

Applies to: Rails `link_to` helper, and `external_link_to`.

The rule reports a call when either:

- the link text is an empty string literal (`link_to "", path`), or
- the call takes a block that produces no text: only icon helpers (`icon`, `inline_svg`, `svg_icon`), only `image_tag` calls with a missing or empty `alt`, or nothing at all.

It passes when the call has `aria-label`, written as `aria: { label: "..." }` or `"aria-label" => "..."`.

### Bad

```erb
<%%= link_to "", "https://facebook.com/guidedrails", class: "icon-facebook" %>
```

```erb
<%%= link_to edit_post_path(post) do %>
  <%%= icon "pencil" %>
<%% end %>
```

```erb
<%%= link_to root_path do %>
  <%%= image_tag "logo.svg", alt: "" %>
<%% end %>
```

### Good

Add visible text:

```erb
<%%= link_to edit_post_path(post) do %>
  <%%= icon "pencil" %> Edit
<%% end %>
```

Or give the image an `alt` that describes the destination:

```erb
<%%= link_to root_path do %>
  <%%= image_tag "logo.svg", alt: "GuidedRails home" %>
<%% end %>
```

Or, when the link has no content that can carry a name, supply `aria-label`:

```erb
<%%= link_to "", "https://facebook.com/guidedrails", class: "icon-facebook",
      aria: { label: "GuidedRails on Facebook" } %>
```

```erb
<%%= link_to edit_post_path(post), aria: { label: "Edit post" } do %>
  <%%= icon "pencil" %>
<%% end %>
```

### Phlex equivalent

```ruby
link_to(edit_post_path(post), aria: { label: "Edit post" }) do
  icon("pencil")
end
```

## AnchorMissingAccessibleName
{:#anchor-missing-accessible-name}

Applies to: HTML `<a>` elements.

The rule reports an `<a>` that has no text content, no child `<img>` with a non-empty `alt`, and no `aria-label`.

### Bad

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/"></a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/")
  PHLEX
) %>

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/"><img src="logo.svg" alt=""></a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/") { img(src: "logo.svg", alt: "") }
  PHLEX
) %>

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/search"><i class="fa fa-search"></i></a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/search") { SearchIcon() }
  PHLEX
) %>

### Good

Add visible text:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/">Home</a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/") { "Home" }
  PHLEX
) %>

Or give the image an `alt` that describes the destination:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/"><img src="logo.svg" alt="GuidedRails home"></a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/") { img(src: "logo.svg", alt: "GuidedRails home") }
  PHLEX
) %>

Or add visually hidden text next to the icon:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/search">
      <i class="fa fa-search" aria-hidden="true"></i>
      <span class="sr-only">Search</span>
    </a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/search") do
      SearchIcon()
      span(class: "sr-only") { "Search" }
    end
  PHLEX
) %>

Or supply `aria-label`:

<%= render Shared::CodeTabs.new(
  erb: <<~ERB,
    <a href="/search" aria-label="Search"><i class="fa fa-search"></i></a>
  ERB
  phlex: <<~PHLEX,
    a(href: "/search", aria: { label: "Search" }) { SearchIcon() }
  PHLEX
) %>

### Text that isn't really there

Any text inside the link counts as a name, including text inside an element your CSS hides from everyone, such as a popover or tooltip that only appears on hover. List those classes under `inaccessible_wrapper_classes` in `.a11y-lint.yml` and both rules will ignore text inside them:

```yaml
inaccessible_wrapper_classes:
  - popover
```

## What these rules don't catch

These rules check that a link has *something* that can act as a name. They don't judge the name, and they give dynamic content the benefit of the doubt. Things you still need to verify yourself:

- **Bad link text.** "Click here", "Read more", and a raw URL all pass. So does `aria-label="link"`. Whether the name describes the destination is yours to judge.
- **Empty `aria-label`.** `aria-label=""` and `aria: { label: "" }` pass. The linter checks that the attribute is present, not that it has a value.
- **`aria-labelledby` and `title`.** Neither satisfies these rules; a link relying on one is still reported. `aria-labelledby` is a valid way to name a link, but a11y-lint is opinionated here and expects text, image `alt`, or `aria-label`. `title` is unreliable as a name: it isn't shown to keyboard or touch users.
- **A non-empty first argument to `link_to`.** Only the literal `""` is reported. `link_to image_tag("logo.svg", alt: ""), root_path`, `link_to icon("pencil"), edit_path`, and `link_to " ", path` all pass, even though each renders a link with no name.
- **Static HTML inside a `link_to` block.** A block containing only `<svg>` or `<i class="fa fa-search"></i>` markup passes. The rule recognizes the `icon`, `inline_svg`, and `svg_icon` helpers and `image_tag`; other content is assumed to produce text.
- **ERB output inside an `<a>`.** `<a href="/"><%%= icon "home" %></a>` passes. Any `<%%= %>` tag is treated as text, because the linter can't see what it renders.
- **Method calls in Phlex.** `a(href: "/") { icon("home") }` and `a(href: "/") { render Icon.new }` pass, since a method call may return text. Capitalized component calls such as `SearchIcon()` are treated as rendering no text. An inline `svg` tag inside a Phlex `a` also passes.
- **Text hidden from assistive tech.** `<a href="/"><span aria-hidden="true">×</span></a>` passes. The linter sees text; a screen reader doesn't.
- **Dynamic values.** `aria: { label: label }` and `alt: post.title` satisfy the rules even if the value is `nil` or blank at runtime.
- **Other elements that act as links.** `<area>` hotspots are covered by [AreaMissingAlt](/rules/images-need-alt-text/#area-missing-alt). Elements with `role="link"` aren't checked.
