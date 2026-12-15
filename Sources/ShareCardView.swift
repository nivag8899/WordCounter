import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct ShareCardView: View {
    @ObservedObject var store: StatsStore

    private var pond: FrogPondState { store.todayPondState }
    private var topApps: [AppRankItem] { Array(store.todayAppBreakdown().prefix(3)) }
    private var hourly: [Int] { store.todayHourlyCounts() }
    private var peakHour: (hour: Int, count: Int)? { store.todayPeakHour() }

    private let frogGreen = Color(red: 0.44, green: 0.84, blue: 0.46)
    private let frogGold = Color(red: 0.98, green: 0.80, blue: 0.34)

    var body: some View {
        ZStack {
            // Deep obsidian-sage atmospheric glass backdrop
            LinearGradient(
                colors: [
                    Color(red: 0.085, green: 0.105, blue: 0.102),
                    Color(red: 0.055, green: 0.064, blue: 0.072)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [frogGold.opacity(0.22), Color.clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 230
            )

            RadialGradient(
                colors: [frogGreen.opacity(0.18), Color.clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 210
            )

            VStack(alignment: .leading, spacing: 16) {
                // Hero count + featured clay frogs
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.todayDisplayDateString)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.55))

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Self.formatNumber(store.todayPrimaryCount))
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)

                            Text(store.countMode.unitLabel)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.62))
                        }

                        Text("中文 \(Self.formatNumber(store.todayStats.cjkChars)) · 英文 \(Self.formatNumber(store.todayStats.englishWords)) · 击键 \(Self.formatNumber(store.todayStats.keystrokes))")
                            .font(.system(size: 11))
                            .foregroundColor(Color.white.opacity(0.52))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 4)

                    if let topFrog = pond.highestTier {
                        VStack(spacing: 4) {
                            MilkFrogView(tier: topFrog, size: 78)
                            Text("\(topFrog.name) · Lv.\(topFrog.rawValue)")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(frogGold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(frogGold.opacity(0.16))
                                )
                        }
                    } else {
                        MilkFrogView(tier: .babyFrog, size: 68, isUnlocked: false)
                    }
                }

                // Today's Pond lineup if multiple frogs
                if pond.frogs.count > 1 {
                    HStack(alignment: .bottom, spacing: 12) {
                        Spacer(minLength: 0)
                        ForEach(pond.frogs) { item in
                            VStack(spacing: 6) {
                                MilkFrogView(tier: item.tier, size: min(52, item.tier.pondDiameter * 0.85))
                                Text(item.tier.shortName)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(Color.white.opacity(0.68))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.055))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                            )
                    )
                }

                // Top 3 Apps
                if !topApps.isEmpty {
                    let maxCount = max(topApps.first?.count ?? 1, 1)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(topApps.enumerated()), id: \.element.id) { index, item in
                            let ratio = max(0.04, min(1.0, Double(item.count) / Double(maxCount)))
                            HStack(spacing: 10) {
                                if let nsImg = AppIconCache.icon(forBundleID: item.bundleID) {
                                    Image(nsImage: nsImg)
                                        .resizable()
                                        .interpolation(.high)
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 20, height: 20)
                                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                                } else {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                            .fill(frogGreen.opacity(0.24))
                                        Text(item.name.first.map { String($0).uppercased() } ?? "A")
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                    }
                                    .frame(width: 20, height: 20)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(item.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        Spacer(minLength: 4)
                                        Text("\(Self.formatNumber(item.count)) \(store.countMode.unitLabel)")
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundColor(.white)
                                            .monospacedDigit()
                                        Text("\(Int((item.share * 100).rounded()))%")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(Color.white.opacity(0.55))
                                            .monospacedDigit()
                                            .frame(width: 32, alignment: .trailing)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.white.opacity(0.09))
                                            Capsule()
                                                .fill(index == 0
                                                      ? AnyShapeStyle(LinearGradient(colors: [frogGreen, frogGold], startPoint: .leading, endPoint: .trailing))
                                                      : AnyShapeStyle(frogGreen.opacity(index == 1 ? 0.65 : 0.40)))
                                                .frame(width: max(4, geo.size.width * ratio))
                                        }
                                    }
                                    .frame(height: 4.5)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.055))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                            )
                    )
                }

                // 24h Rhythm Sparkline
                let maxHour = max(hourly.max() ?? 0, 1)
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .bottom, spacing: 3.5) {
                        ForEach(0..<24, id: \.self) { hour in
                            let val = hourly[hour]
                            let ratio = CGFloat(val) / CGFloat(maxHour)
                            let isPeak = peakHour?.hour == hour && val > 0
                            let h = val > 0 ? max(5, ratio * 32) : 2.5
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(
                                    isPeak
                                        ? AnyShapeStyle(LinearGradient(colors: [frogGold, frogGreen], startPoint: .top, endPoint: .bottom))
                                        : AnyShapeStyle(val > 0 ? frogGreen.opacity(0.50) : Color.white.opacity(0.10))
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: h)
                        }
                    }
                    .frame(height: 34, alignment: .bottom)

                    HStack {
                        Text("00")
                        Spacer()
                        Text("06")
                        Spacer()
                        Text("12")
                        Spacer()
                        Text("18")
                        Spacer()
                        Text("23")
                    }
                    .font(.system(size: 9.5))
                    .foregroundColor(Color.white.opacity(0.38))
                    .monospacedDigit()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.055))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                        )
                )

                // Quiet signature
                HStack {
                    Text("图鉴 \(store.unlockedFrogTiers.count)/\(FrogTier.allCases.count)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.42))
                    Spacer()
                    Text("WordCounter")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.45))
                }
                .padding(.horizontal, 2)
            }
            .padding(20)
        }
        .frame(width: 380)
        .fixedSize(horizontal: true, vertical: true)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
    }

    private static func formatNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

@MainActor
enum ShareCardRenderer {
    /// Renders the share card at true 4x Ultra-HD sRGB resolution (~1520px wide) with razor-sharp vector typography and vibrant colors.
    static func renderPNGData(store: StatsStore, scale: Int = 4) -> Data? {
        let view = ShareCardView(store: store)
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(.dark)

        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(max(1, scale))
        renderer.isOpaque = false
        renderer.colorMode = .nonLinear

        let scaleFloat = CGFloat(max(1, scale))
        var sRGBImage: CGImage?
        renderer.render { size, renderInContext in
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
