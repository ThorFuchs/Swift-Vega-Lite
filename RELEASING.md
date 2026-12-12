# Releasing

1. Update the changelog and verify the bundled version, hashes, licences and
   `NOTICE`. Check the Vega and Vega-Lite release notes and wait at least two weeks
   after upstream publication before adopting an update.
2. Run `swift test`, `swift test -c release` and `Scripts/build-docc.sh`.
3. Ensure CI passes on the release commit and the README requirements and
   supported-platform claims match the evidence.
4. Set the version and release date in `CITATION.cff` and the `from:` version
   in the README and `GettingStarted.md`.
5. Commit the release changes, create an annotated version tag on that commit,
   and publish release notes with the user-visible changes and the Vega and
   Vega-Lite versions. The Swift Package Index rebuilds the documentation for the new tag.

To update the engines, run `Scripts/update-upstream.sh <vega> <vega-lite> <vega-interpreter>`
with exact versions, review the diff including `Licenses/`, update
`VegaLiteRenderer.vegaVersion` and `vegaLiteVersion`, run
`node Tests/Engine/engine-test.js`, and bump
`ArtworkKey.currentRevision` if output can change. `--notices` regenerates only
the licence files. Keep `WebRenderHost.swift` identical to the shared host
described in [the engine package contract](Documentation/ENGINE-PACKAGE-CONTRACT.md).
