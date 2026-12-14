# Security and limits

Understand what a chart can do and the bounds on its work.

## Input

A chart is JSON, so it can't contain JavaScript functions. Before Vega-Lite
sees a chart, [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) parses it as
strict RFC 8259 JSON with finite limits; comments, trailing commas, `NaN` and
duplicate keys are errors with a position. Then the package rejects the `url`
key (external data and images) and the `href` key (links) anywhere, and any
string that refers to an external resource (`http:`, `https:`, `file:`,
`ftp:`, `blob:`, `javascript:`, `//`, `url(` or a `data:` URL). The top-level
`$schema` is the exception; Vega-Lite ignores it. Strings that only mention a
URL in the middle of a title are text and are allowed.

## Engine

JavaScriptCore runs the bundled Vega and Vega-Lite with no DOM, no network and
no file access; the only host function it receives measures text with CoreText.
Vega compiles expressions in a chart to JavaScript by default. This package
uses Vega's expression interpreter instead, so no chart text becomes code, and
the interpreter allows only Vega's own expression functions. Data loading is
replaced by a loader that refuses every request, and image marks are rejected,
so a value computed by an expression can't load anything either.

Before the SVG is returned, it's checked to contain no links, images, scripts,
style sheets, event attributes or references other than to its own elements.
Vega escapes every attribute value and text it writes.

Swift-VectorKit, on macOS and iOS, draws the finished SVG to PDF without a
DTD, network or file access. On visionOS, WebKit draws it instead; its page loads bundled resources under a
restrictive Content Security Policy, a content rule blocks HTTP and HTTPS, and
navigation away from the page is rejected.

These layers reduce exposure but aren't a general-purpose sandbox. Apps that
accept untrusted charts should apply their own size and resource policies.

## Limits

``VegaLiteRenderer/maximumSourceLength`` is 1,000,000 Swift characters, JSON
nesting is limited to 128 levels, and Swift-JSON's resource limits bound the
parser's memory and work. While rendering, a chart may create at most
1,000,000 rows in its transforms, 100,000 rows in one `sequence`, 10,000
samples in a density, loess or regression line, 10,000 bins, and 10,000 axis
ticks or legend entries. A rendered chart is at most
``VegaLiteOptions/maximumDimension`` points wide and high. A chart that exceeds
a limit is rejected with ``VegaLiteError/parse(_:)``.

JavaScriptCore has no deadline: within these limits, work still grows with the
data, so very large data sets take correspondingly long. Waiting for WebKit is
limited to 60 seconds, and loading, drawing and PDF creation each have a
30-second deadline.
