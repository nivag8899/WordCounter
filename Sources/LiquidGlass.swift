import SwiftUI
import AppKit

// ImageRenderer cannot capture the compositor's native glass layer.
#if SNAPSHOTS
private let liveMaterials = false
#else
private let liveMaterials = true
#endif

extension View {
    @ViewBuilder
    func statisticGlass(shape: RoundedRectangle, dark: Bool) -> some View {
        let rim = LinearGradient(colors: [.white.opacity(dark ? 0.30 : 0.96), .white.opacity(0.09),
                                         .white.opacity(dark ? 0.18 : 0.68)],
                                 startPoint: .top, endPoint: .bottom)
        if #available(macOS 26.0, *), liveMaterials {
            self.glassEffect(.clear, in: shape)
                .overlay(shape.strokeBorder(rim, lineWidth: 0.95))
        } else {
            self.background(dark ? Color.black.opacity(0.27) : Color.white.opacity(0.26), in: shape)
                .overlay(shape.strokeBorder(rim, lineWidth: 0.95))
        }
    }

    /// Applies true macOS 26 Liquid Glass to interactive floating controls (navigation pills, icon buttons)
    /// while preserving a delicate specular glass rim across both live compositing and snapshot renders.
    @ViewBuilder
    func liquidGlassControl<S: InsettableShape>(
        in shape: S,
        isDark: Bool,
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        let baseFill = isDark ? Color.white.opacity(0.085) : Color.white.opacity(0.52)
        let rimGradient = LinearGradient(
            colors: [
                isDark ? Color.white.opacity(0.24) : Color.white.opacity(0.92),
                isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.08)
            ],
            startPoint: .top,
            endPoint: .bottom
        )

        if #available(macOS 26.0, *), liveMaterials {
            let base = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            let styled = interactive ? base.interactive() : base
            self
                .background(baseFill, in: shape)
                .overlay(shape.strokeBorder(rimGradient, lineWidth: 0.75))
                .glassEffect(styled, in: shape)
        } else if !liveMaterials {
            self
                .background(baseFill, in: shape)
                .overlay(shape.strokeBorder(rimGradient, lineWidth: 0.75))
                .shadow(color: .black.opacity(0.065), radius: 2, y: 1)
        } else {
            self
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(rimGradient, lineWidth: 0.75))
        }
    }

    /// Whisper-light translucent content layer designed to sit harmoniously inside a Liquid Glass popover
    /// without blocking macOS Tahoe's optical lensing or creating heavy opaque boxes.
    @ViewBuilder
    func liquidSoftSurface(
        cornerRadius: CGFloat = 18,
        isDark: Bool,
        tint: Color? = nil
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        self
            .background {
                ZStack {
                    shape.fill(isDark ? Color.white.opacity(0.055) : Color.white.opacity(0.42))
                    if let tint {
                        shape.fill(tint)
                    }
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            isDark ? Color.white.opacity(0.18) : Color.white.opacity(0.85),
                            isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.06)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
            )
    }
}

@MainActor
enum AppIconCache {
    private static var cache: [String: NSImage] = [:]
    private static var missed: Set<String> = []

    static func icon(forBundleID bundleID: String) -> NSImage? {
        if let cached = cache[bundleID] {
            return cached
        }
        if missed.contains(bundleID) {
            return nil
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            missed.insert(bundleID)
            return nil
        }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        cache[bundleID] = img
        return img
    }
}
