import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct ShareCardView: View {
    @ObservedObject var store: StatsStore

    private let paper = Color(red: 0.995, green: 0.988, blue: 0.956)
    private let butter = Color(red: 1, green: 0.893, blue: 0.594)
    private let graphite = Color(red: 0.076, green: 0.077, blue: 0.082)
    private let width: CGFloat = 380
    private let margin: CGFloat = 24
    private let verticalMargin: CGFloat = 22

    var body: some View {
        let apps = Array(store.todayAppBreakdown().prefix(3))
        let lead = store.todayPondState.highestTier
        let cover = RoundedRectangle(cornerRadius: 28, style: .continuous)

        VStack(spacing: 0) {
            coverStory(lead)
                .background(graphite)
                // Let a soft reflection of the image continue under the edge of the chart.
                .background(alignment: .bottomTrailing) {
                    portrait(lead ?? .babyFrog)
                        .blur(radius: 17)
                        .opacity(0.65)
                        .accessibilityHidden(true)
                }
            VStack(spacing: 18) {
                rhythm
                rule
                ranking(apps)
            }
            .padding(.horizontal, margin)
            .padding(.top, 20)
            .padding(.bottom, 24)
            .background(graphite.opacity(0.72))
            .overlay(alignment: .top) {
                Rectangle().fill(glint).frame(height: 0.75)
            }
        }
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(paper)
        .background(graphite)
        .clipShape(cover)
        .overlay { cover.strokeBorder(glint, lineWidth: 0.8) }
    }

    private var rule: some View {
        Rectangle().fill(paper.opacity(0.15)).frame(height: 0.6)
    }

    private var glint: LinearGradient {
        LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.09), .white.opacity(0.24)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private func coverStory(_ lead: FrogTier?) -> some View {
        let stats = store.todayStats
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "keyboard.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(butter)
                Text("WordCounter")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(-0.45)
                Spacer()
                Text(store.todayDisplayDateString)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(paper.opacity(0.82))
            }

            HStack(alignment: .firstTextBaseline, spacing: 9) {
                let total = store.todayPrimaryCount.formatted()
                Text(total)
                    .font(.system(size: 116, weight: .semibold))
                    .tracking(total.count <= 7 ? -2 : 0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.15)
                    .padding(.leading, -4)
                Text(store.countMode.unitLabel)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(butter)
                    .fixedSize()
            }
            .frame(height: 114)
            .padding(.top, 6)

            VStack(alignment: .leading, spacing: 9) {
                metric("中文", stats.cjkChars)
                metric("英文", stats.englishWords)
                metric("击键", stats.keystrokes)
            }
            .frame(width: 122, alignment: .leading)
            .padding(.top, 10)
            Spacer(minLength: 0)
            collection(lead)
        }
        .padding(.horizontal, margin)
        .padding(.vertical, verticalMargin)
        .frame(height: 384)
        .background(alignment: .bottomTrailing) {
            portrait(lead ?? .babyFrog)
        }
        .background {
            RadialGradient(colors: [paper.opacity(0.16), .clear], center: UnitPoint(x: 0.83, y: 0.6),
                           startRadius: 0, endRadius: 268)
        }
        .clipped()
    }

    private func portrait(_ tier: FrogTier) -> some View {
        // Keep outstretched limbs and glowing silhouettes inside the crop.
        let crop: (size: CGFloat, x: CGFloat, y: CGFloat)
        switch tier {
        case .angel, .god:
            crop = (248, 3, -3)
        case .babyFrog, .fish, .bean:
            crop = (238, 1, -1)
        case .cat:
            crop = (318, 34, 78)
        case .mouse, .chick:
            crop = (270, 7, 31)
        case .powder, .milkyFrog:
            crop = (300, 30, 51)
        case .egg:
            crop = (294, 22, 55)
        }
        return MilkFrogView(tier: tier, size: crop.size, isUnlocked: true)
            .shadow(color: .black.opacity(0.32), radius: 14, y: 8)
            .offset(x: crop.x, y: crop.y)
    }

    // Keep the full value for outliers, omitting grouping separators only in very narrow columns.
    private func detail(_ value: Int) -> String {
        value >= 1_000_000_000_000_000 ? String(value) : value.formatted()
    }

    private func metric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(paper.opacity(0.66))
            Text(detail(value))
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .frame(height: 23)
        }
    }

    // Sample the same portrait behind the badge. ImageRenderer has no live window backdrop.
    private func collection(_ lead: FrogTier?) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "square.grid.2x2.fill").foregroundStyle(butter)
            Text("图鉴")
            Text("\(store.unlockedFrogTiers.count)/\(FrogTier.allCases.count)")
                .monospacedDigit()
            if let tier = lead {
                Rectangle().fill(paper.opacity(0.28))
                    .frame(width: 0.6, height: 10)
                    .padding(.horizontal, 3)
                Text(tier.name)
            }
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 13)
        .frame(height: 33)
        .background(alignment: .bottomLeading) {
            portrait(lead ?? .babyFrog)
                .frame(width: width, alignment: .trailing)
                .offset(x: -margin, y: verticalMargin)
                .blur(radius: 8)
                .background(graphite)
                .opacity(0.45)
                .accessibilityHidden(true)
        }
        .background { Capsule().fill(glint.opacity(0.58)).background(.black) }
        .clipShape(Capsule())
        .overlay { Capsule().strokeBorder(glint, lineWidth: 0.85) }
    }

    private var rhythm: some View {
        let hours = store.todayHourlyCounts()
        let peak = store.todayPeakHour()
        return VStack(spacing: 12) {
            HStack {
                Text("24 小时节律")
                Spacer()
                if let peak {
                    Text("高峰  " + String(format: "%02d:00", peak.hour))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(butter)
                }
            }
            .font(.system(size: 13, weight: .semibold))

            HStack(alignment: .bottom, spacing: 0) {
                ForEach(hours.indices, id: \.self) { hour in
                    let value = hours[hour]
                    let ratio = CGFloat(value) / CGFloat(peak?.count ?? 1)
                    let isPeak = hour == peak?.hour
                    let fill = isPeak ? butter : paper.opacity(value > 0 ? 0.66 : 0.18)
                    VStack(spacing: 6) {
                        Capsule()
                            .fill(fill)
                            .frame(width: 7, height: value > 0 ? max(5, 44 * ratio) : 2.5)
                            .shadow(color: isPeak ? butter.opacity(0.3) : .clear, radius: 5)
                        Text(hour.isMultiple(of: 6) || hour == 23 ? String(format: "%02d", hour) : " ")
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(paper.opacity(0.56))
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func ranking(_ apps: [AppRankItem]) -> some View {
        VStack(spacing: 12) {
            if apps.isEmpty {
                Text("暂无应用记录")
                    .font(.system(size: 13))
                    .foregroundStyle(paper.opacity(0.65))
                    .padding(.vertical, 6)
            } else {
                ForEach(Array(apps.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 10) {
                        Text(String(format: "%02d", index + 1))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(index == 0 ? butter : paper.opacity(0.52))
                        Text(item.name.isEmpty ? "未知应用" : item.name)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(detail(item.count)) \(store.countMode.unitLabel)")
                            .font(.system(size: item.count >= 1_000_000_000_000 ? 10.5 : 13, weight: .medium))
                            .fixedSize()
                        Text(item.share.formatted(.percent.precision(.fractionLength(0))))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(paper.opacity(0.64))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: 40, alignment: .trailing)
                    }
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                }
            }
        }
    }
}

@MainActor
enum ShareCardRenderer {
    /// Use a fixed output color space even when AppKit supplies HDR assets.
    static func renderPNGData(store: StatsStore, scale: Int = 4) -> Data? {
        let view = ShareCardView(store: store)
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(.dark)

        return renderSRGB(view, scale: scale)
    }

    static func renderSRGB<V: View>(_ view: V, scale: Int) -> Data? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(max(1, scale))
        renderer.isOpaque = false
        renderer.colorMode = .nonLinear

        let scaleFloat = CGFloat(max(1, scale))
        var sRGBImage: CGImage?
        renderer.render(rasterizationScale: scaleFloat) { size, renderInContext in
            let width = Int((size.width * scaleFloat).rounded())
            let height = Int((size.height * scaleFloat).rounded())
            guard width > 0, height > 0,
                  let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(
                      data: nil,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: 0,
                      space: sRGB,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return
            }
            ctx.interpolationQuality = .high
            ctx.scaleBy(x: scaleFloat, y: scaleFloat)
            renderInContext(ctx)
            sRGBImage = ctx.makeImage()
        }

        guard let finalImage = sRGBImage else { return nil }

        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(dest, finalImage, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    @discardableResult
    static func copyToClipboard(store: StatsStore) -> Bool {
        guard let pngData = renderPNGData(store: store, scale: 4) else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(pngData, forType: .png)
        if let nsImage = NSImage(data: pngData), let tiff = nsImage.tiffRepresentation {
            pasteboard.setData(tiff, forType: .tiff)
        }
        return true
    }
}
