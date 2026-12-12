# ``VegaLiteRenderer``

## Topics

### Creating a renderer

- ``shared``
- ``init(store:engine:)``

### Managing the renderer's lifecycle

- ``prewarm()``
- ``reset()``

### Rendering

- ``render(_:options:)``
- ``render(batch:)``
- ``Request``
- ``svg(_:options:)``
- ``engine``

### Caching and persisting results

- ``cached(_:options:)``
- ``store``
- ``artworkKey(_:options:)``

### Inspecting the bundled engine

- ``vegaLiteVersion``
- ``vegaVersion``
- ``engineVersion``
- ``maximumSourceLength``
