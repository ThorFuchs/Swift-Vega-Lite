// SPDX-License-Identifier: Apache-2.0
import SwiftUI

extension EnvironmentValues {
    /// The renderer for ``VegaLiteView``s that don't name one in their initializer.
    @Entry var vegaLiteRenderer: VegaLiteRenderer? = nil
}

extension View {
    /// Uses a renderer for chart views in this view hierarchy.
    ///
    /// The renderer owns its own WebKit view and cache. An ``VegaLiteView`` uses
    /// this renderer unless its initializer names a renderer other than
    /// ``VegaLiteRenderer/shared``. Without this modifier, views use the shared renderer.
    ///
    /// - Parameter renderer: The renderer to use for descendant chart views.
    /// - Returns: A view whose chart views render with `renderer`.
    public func vegaLiteRenderer(_ renderer: VegaLiteRenderer) -> some View {
        environment(\.vegaLiteRenderer, renderer)
    }
}
