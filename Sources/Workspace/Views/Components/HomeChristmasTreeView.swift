import SwiftUI
import AppKit
import CoreGraphics

/// Limited-time festive Christmas tree anchored in the bottom-right corner of the Home screen behind tiles.
/// Features organic wind sway, twinkling holiday lights, glossy baubles, an appsdotmac logo star topper,
/// and gradual snow accumulation on boughs and ornaments whenever Snowing atmosphere is active.
public struct HomeChristmasTreeView: View {
    public let isWeatherAtmosphereEnabled: Bool
    public let weatherAtmosphereMode: WeatherAtmosphereMode
    public let weatherTimeOfDayMode: WeatherTimeOfDayMode
    
    @ObservedObject private var weatherService = WeatherService.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var isAppActive: Bool = NSApplication.shared.isActive
    @State private var snowAccumulation: Double = 0.0
    
    public init(
        isWeatherAtmosphereEnabled: Bool,
        weatherAtmosphereMode: WeatherAtmosphereMode,
        weatherTimeOfDayMode: WeatherTimeOfDayMode
    ) {
        self.isWeatherAtmosphereEnabled = isWeatherAtmosphereEnabled
        self.weatherAtmosphereMode = weatherAtmosphereMode
        self.weatherTimeOfDayMode = weatherTimeOfDayMode
    }
    
    /// Exclusive cutoff at midnight starting January 7, 2027 so the tree remains active throughout January 6, 2027.
    public static var holidayExpirationDate: Date {
        var comps = DateComponents()
        comps.year = 2027
        comps.month = 1
        comps.day = 7
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return Calendar.current.date(from: comps) ?? Date(timeIntervalSince1970: 1_799_280_000)
    }
    
    /// Returns true while the limited-time festive Christmas tree season is active (through Jan 6, 2027).
    public static func isHolidaySeasonActive(at date: Date = Date()) -> Bool {
        date < holidayExpirationDate
    }
    
    private var isSnowingNow: Bool {
        HomeWeatherAtmosphereView.isSnowActive(
            atmosphereEnabled: isWeatherAtmosphereEnabled,
            mode: weatherAtmosphereMode,
            weatherService: weatherService
        )
    }
    
    private static let goldenAppsDotMacLogo: CGImage? = loadGoldenAppsDotMacLogo()
    
    private static func loadGoldenAppsDotMacLogo() -> CGImage? {
        var candidates: [String] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Images/appsdotmac_logo.png").path)
            candidates.append(resourceURL.appendingPathComponent("appsdotmac_logo.png").path)
        }
        if let url = Bundle.main.url(forResource: "appsdotmac_logo", withExtension: "png", subdirectory: "Images")
            ?? Bundle.main.url(forResource: "appsdotmac_logo", withExtension: "png") {
            candidates.append(url.path)
        }
        candidates.append("Resources/Images/appsdotmac_logo.png")
        
        var sourceCGImage: CGImage?
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            if let img = NSImage(contentsOfFile: path),
               let tiff = img.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let cg = rep.cgImage {
                sourceCGImage = cg
                break
            }
        }
        guard let cgSrc = sourceCGImage else { return nil }
        
        let w = cgSrc.width
        let h = cgSrc.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &rgba,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        
        ctx.draw(cgSrc, in: CGRect(x: 0, y: 0, width: w, height: h))
        
        // Extract crisp alpha from dark monogram strokes and shade with a metallic gold vertical gradient
        for y in 0..<h {
            let t = h > 1 ? Double(y) / Double(h - 1) : 0.0
            // Bright champagne top (#FFF7CC) -> vivid star gold mid (#FDE047) -> rich amber gold bottom (#F59E0B)
            let goldR: Double
            let goldG: Double
            let goldB: Double
            if t < 0.5 {
                let k = t * 2.0
                goldR = (255.0 + (253.0 - 255.0) * k) / 255.0
                goldG = (247.0 + (224.0 - 247.0) * k) / 255.0
                goldB = (204.0 + (71.0 - 204.0) * k) / 255.0
            } else {
                let k = (t - 0.5) * 2.0
                goldR = (253.0 + (245.0 - 253.0) * k) / 255.0
                goldG = (224.0 + (158.0 - 224.0) * k) / 255.0
                goldB = (71.0 + (11.0 - 71.0) * k) / 255.0
            }
            
            for x in 0..<w {
                let idx = (y * w + x) * 4
                let r = Double(rgba[idx]) / 255.0
                let g = Double(rgba[idx + 1]) / 255.0
                let b = Double(rgba[idx + 2]) / 255.0
                let a = Double(rgba[idx + 3]) / 255.0
                let lum = 0.299 * r + 0.587 * g + 0.114 * b
                let alpha = min(1.0, max(0.0, (0.82 - lum) / 0.57)) * a
                
                rgba[idx] = UInt8((goldR * alpha * 255.0).rounded())
                rgba[idx + 1] = UInt8((goldG * alpha * 255.0).rounded())
                rgba[idx + 2] = UInt8((goldB * alpha * 255.0).rounded())
                rgba[idx + 3] = UInt8((alpha * 255.0).rounded())
            }
        }
        
        return ctx.makeImage()
    }
    
    public var body: some View {
        let isDark = colorScheme == .dark
        let snowing = isSnowingNow
        
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !isAppActive)) { timeline in
            Canvas { context, size in
                guard Self.isHolidaySeasonActive(at: timeline.date) else { return }
                let t = timeline.date.timeIntervalSinceReferenceDate
                let isNight = HomeWeatherAtmosphereView.isNight(
                    at: timeline.date,
                    mode: weatherAtmosphereMode,
                    timeOfDayMode: weatherTimeOfDayMode,
                    weatherService: weatherService
                )
                drawChristmasTree(
                    context: &context,
                    size: size,
                    time: t,
                    isDark: isDark,
                    isNight: isNight,
                    isSnowing: snowing,
                    snowAmount: snowAccumulation
                )
            }
        }
        .opacity(isDark ? 0.88 : 0.82)
        .task(id: "\(snowing)-\(isAppActive)") {
            guard isAppActive else { return }
            let target = snowing ? 1.0 : 0.0
            let step = snowing ? (0.25 / 45.0) : -(0.25 / 12.0)
            while !Task.isCancelled && ((snowing && snowAccumulation < target) || (!snowing && snowAccumulation > target)) {
                try? await Task.sleep(for: .milliseconds(250))
                if Task.isCancelled { break }
                await MainActor.run {
                    snowAccumulation = min(1.0, max(0.0, snowAccumulation + step))
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isAppActive = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            isAppActive = false
        }
        .transaction { $0.animation = nil }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
    
    // MARK: - Progressive Wind Sway Helper
    private func windSway(heightFraction: Double, time: Double, isSnowing: Bool) -> Double {
        let h = min(1.0, max(0.0, heightFraction))
        let gust = sin(time * 0.48) * 5.2 + sin(time * 1.15 + 0.9) * 2.1 + cos(time * 0.23) * 3.0
        let stormBoost = isSnowing ? 1.18 : 1.0
        return gust * stormBoost * pow(h, 1.55)
    }
    
    // MARK: - Main Tree Composition
    private func drawChristmasTree(
        context: inout GraphicsContext,
        size: CGSize,
        time: Double,
        isDark: Bool,
        isNight: Bool,
        isSnowing: Bool,
        snowAmount: Double
    ) {
        guard size.width > 240 && size.height > 240 else { return }
        
        let treeHeight = min(340.0, max(210.0, size.height * 0.44))
        let maxHalfWidth = treeHeight * 0.42
        let baseX = size.width - 138.0
        let baseY = size.height - 6.0
        
        // 1. Ground shadow & warm holiday ambient floor glow
        drawFloorShadowAndGlow(
            context: &context,
            baseX: baseX,
            baseY: baseY,
            maxHalfWidth: maxHalfWidth,
            isDark: isDark,
            isNight: isNight,
            snowAmount: snowAmount
        )
        
        // 2. Tapered wooden trunk (trunk height = bottom 12% of total height)
        let trunkTopY = baseY - treeHeight * 0.14
        let trunkSway = windSway(heightFraction: 0.12, time: time, isSnowing: isSnowing) * 0.35
        var trunk = Path()
        trunk.move(to: CGPoint(x: baseX - maxHalfWidth * 0.11, y: baseY))
        trunk.addLine(to: CGPoint(x: baseX + maxHalfWidth * 0.11, y: baseY))
        trunk.addLine(to: CGPoint(x: baseX + trunkSway + maxHalfWidth * 0.065, y: trunkTopY))
        trunk.addLine(to: CGPoint(x: baseX + trunkSway - maxHalfWidth * 0.065, y: trunkTopY))
        trunk.closeSubpath()
        context.fill(
            trunk,
            with: .linearGradient(
                Gradient(colors: [Color(hex: "3E2723"), Color(hex: "5D4037"), Color(hex: "2D1B18")]),
                startPoint: CGPoint(x: baseX - maxHalfWidth * 0.10, y: baseY),
                endPoint: CGPoint(x: baseX + maxHalfWidth * 0.10, y: trunkTopY)
            )
        )
        
        // Tier geometry descriptors (bottom-to-top so upper tiers layer cleanly over lower ones)
        struct TierSpec {
            let baseFrac: Double
            let apexFrac: Double
            let halfWidthFactor: Double
            let lobes: Int
            let snowDelay: Double
        }
        let tiers: [TierSpec] = [
            TierSpec(baseFrac: 0.11, apexFrac: 0.42, halfWidthFactor: 1.00, lobes: 7, snowDelay: 0.28),
            TierSpec(baseFrac: 0.28, apexFrac: 0.59, halfWidthFactor: 0.83, lobes: 6, snowDelay: 0.20),
            TierSpec(baseFrac: 0.45, apexFrac: 0.74, halfWidthFactor: 0.66, lobes: 5, snowDelay: 0.12),
            TierSpec(baseFrac: 0.61, apexFrac: 0.87, halfWidthFactor: 0.48, lobes: 4, snowDelay: 0.05),
            TierSpec(baseFrac: 0.75, apexFrac: 0.96, halfWidthFactor: 0.31, lobes: 3, snowDelay: 0.00)
        ]
        
        // 3. Overlapping Evergreen Boughs + Gradual Snow Caps
        let evergreenLight = Color(hex: isNight ? "1B5E3A" : "227246")
        let evergreenMid = Color(hex: isNight ? "12472B" : "185C37")
        let evergreenDeep = Color(hex: isNight ? "092819" : "0E3B23")
        
        for (idx, tier) in tiers.enumerated() {
            let tierSwayBase = windSway(heightFraction: tier.baseFrac, time: time, isSnowing: isSnowing)
            let tierSwayApex = windSway(heightFraction: tier.apexFrac, time: time, isSnowing: isSnowing)
            let bottomY = baseY - treeHeight * tier.baseFrac
            let apexY = baseY - treeHeight * tier.apexFrac
            let halfW = maxHalfWidth * tier.halfWidthFactor
            
            let apexPt = CGPoint(x: baseX + tierSwayApex, y: apexY)
            let leftCorner = CGPoint(x: baseX + tierSwayBase - halfW, y: bottomY)
            let rightCorner = CGPoint(x: baseX + tierSwayBase + halfW, y: bottomY)
            
            let boughPath = makeScallopedTierPath(
                apex: apexPt,
                leftCorner: leftCorner,
                rightCorner: rightCorner,
                lobes: tier.lobes,
                droop: treeHeight * 0.028
            )
            
            // Soft shadow under each upper tier for depth
            if idx > 0 {
                var shadowCtx = context
                shadowCtx.translateBy(x: 0, y: 5)
                shadowCtx.fill(boughPath, with: .color(Color.black.opacity(isDark ? 0.28 : 0.16)))
            }
            
            context.fill(
                boughPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: evergreenLight, location: 0.0),
                        .init(color: evergreenMid, location: 0.55),
                        .init(color: evergreenDeep, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: apexPt.x - halfW * 0.2, y: apexPt.y),
                    endPoint: CGPoint(x: rightCorner.x, y: bottomY)
                )
            )
            
            context.stroke(
                boughPath,
                with: .color(Color(hex: isNight ? "34D399" : "4ADE80").opacity(isNight ? 0.14 : 0.18)),
                lineWidth: 0.9
            )
            
            // Gradual snow cap settling across shoulders & scalloped bough tips
            let tierSnow = min(1.0, max(0.0, snowAmount * 1.25 - tier.snowDelay))
            if tierSnow > 0.02 {
                drawTierSnowCap(
                    context: &context,
                    apex: apexPt,
                    leftCorner: leftCorner,
                    rightCorner: rightCorner,
                    lobes: tier.lobes,
                    droop: treeHeight * 0.028,
                    tierSnow: tierSnow,
                    isDark: isDark,
                    isNight: isNight
                )
            }
        }
        
        // 4. Curved Garlands & Twinkling Christmas Lights
        drawGarlandsAndLights(
            context: &context,
            baseX: baseX,
            baseY: baseY,
            treeHeight: treeHeight,
            maxHalfWidth: maxHalfWidth,
            time: time,
            isDark: isDark,
            isNight: isNight,
            isSnowing: isSnowing
        )
        
        // 5. Glossy Baubles with Wind Pendulum Lag & Optional Snow Dusting
        drawBaubles(
            context: &context,
            baseX: baseX,
            baseY: baseY,
            treeHeight: treeHeight,
            maxHalfWidth: maxHalfWidth,
            time: time,
            isDark: isDark,
            isNight: isNight,
            isSnowing: isSnowing,
            snowAmount: snowAmount
        )
        
        // 6. Glowing Star Topper in the Exact Shape of the appsdotmac Logo
        let topSway = windSway(heightFraction: 0.985, time: time, isSnowing: isSnowing)
        let tipCenter = CGPoint(x: baseX + topSway, y: baseY - treeHeight * 0.975)
        let tipTiltAngle = Angle(degrees: (topSway - windSway(heightFraction: 0.78, time: time, isSnowing: isSnowing)) * 0.85)
        drawAppsDotMacTopper(
            context: &context,
            center: tipCenter,
            treeHeight: treeHeight,
            tilt: tipTiltAngle,
            time: time,
            isDark: isDark,
            isNight: isNight
        )
    }
    
    // MARK: - Helpers: Floor Shadow & Snow Mound
    private func drawFloorShadowAndGlow(
        context: inout GraphicsContext,
        baseX: Double,
        baseY: Double,
        maxHalfWidth: Double,
        isDark: Bool,
        isNight: Bool,
        snowAmount: Double
    ) {
        let glowRadius = maxHalfWidth * 1.45
        let glowCenter = CGPoint(x: baseX, y: baseY - maxHalfWidth * 0.25)
        context.fill(
            Path(ellipseIn: CGRect(
                x: glowCenter.x - glowRadius,
                y: glowCenter.y - glowRadius * 0.45,
                width: glowRadius * 2.0,
                height: glowRadius * 0.90
            )),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(hex: "F59E0B").opacity(isNight ? 0.16 : 0.10), location: 0.0),
                    .init(color: Color(hex: "10B981").opacity(isNight ? 0.08 : 0.05), location: 0.55),
                    .init(color: .clear, location: 1.0)
                ]),
                center: glowCenter,
                startRadius: 0,
                endRadius: glowRadius
            )
        )
        
        let shadowRect = CGRect(
            x: baseX - maxHalfWidth * 0.95,
            y: baseY - 10.0,
            width: maxHalfWidth * 1.90,
            height: 18.0
        )
        context.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color.black.opacity(isDark ? 0.34 : 0.14))
        )
        
        if snowAmount > 0.04 {
            let moundW = maxHalfWidth * (0.45 + 0.55 * snowAmount)
            let moundH = 6.0 + 10.0 * snowAmount
            let moundRect = CGRect(x: baseX - moundW, y: baseY - moundH * 0.72, width: moundW * 2.0, height: moundH)
            context.fill(
                Path(ellipseIn: moundRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(hex: isNight ? "E0F2FE" : "FFFFFF").opacity(0.68 * snowAmount), location: 0.0),
                        .init(color: Color(hex: "BAE6FD").opacity(0.32 * snowAmount), location: 0.7),
                        .init(color: .clear, location: 1.0)
                    ]),
                    center: CGPoint(x: baseX, y: baseY - moundH * 0.25),
                    startRadius: 0,
                    endRadius: moundW
                )
            )
        }
    }
    
    // MARK: - Helpers: Scalloped Evergreen Bough & Snow Caps
    private func makeScallopedTierPath(
        apex: CGPoint,
        leftCorner: CGPoint,
        rightCorner: CGPoint,
        lobes: Int,
        droop: Double
    ) -> Path {
        var path = Path()
        path.move(to: apex)
        
        let rightCtrl = CGPoint(
            x: (apex.x + rightCorner.x) * 0.5 + (rightCorner.x - apex.x) * 0.14,
            y: (apex.y + rightCorner.y) * 0.52
        )
        path.addQuadCurve(to: rightCorner, control: rightCtrl)
        
        let totalSpanX = rightCorner.x - leftCorner.x
        let count = max(2, lobes)
        for i in stride(from: count, through: 1, by: -1) {
            let xEnd = leftCorner.x + totalSpanX * (Double(i - 1) / Double(count))
            let xMid = leftCorner.x + totalSpanX * ((Double(i) - 0.5) / Double(count))
            let endPt = CGPoint(x: xEnd, y: rightCorner.y)
            let ctrlPt = CGPoint(x: xMid, y: rightCorner.y + droop)
            path.addQuadCurve(to: endPt, control: ctrlPt)
        }
        
        let leftCtrl = CGPoint(
            x: (apex.x + leftCorner.x) * 0.5 - (apex.x - leftCorner.x) * 0.14,
            y: (apex.y + leftCorner.y) * 0.52
        )
        path.addQuadCurve(to: apex, control: leftCtrl)
        path.closeSubpath()
        return path
    }
    
    private func drawTierSnowCap(
        context: inout GraphicsContext,
        apex: CGPoint,
        leftCorner: CGPoint,
        rightCorner: CGPoint,
        lobes: Int,
        droop: Double,
        tierSnow: Double,
        isDark: Bool,
        isNight: Bool
    ) {
        let snowMain = isNight ? Color(hex: "E0F2FE") : Color.white
        let snowRim = Color(hex: "BAE6FD")
        
        // 1. Upper shoulder snow blanket draping down from apex toward both sides
        let spread = 0.25 + 0.62 * tierSnow
        let rightEdge = CGPoint(
            x: apex.x + (rightCorner.x - apex.x) * spread,
            y: apex.y + (rightCorner.y - apex.y) * spread
        )
        let leftEdge = CGPoint(
            x: apex.x + (leftCorner.x - apex.x) * spread,
            y: apex.y + (leftCorner.y - apex.y) * spread
        )
        let depthDrop = (rightCorner.y - apex.y) * (0.14 + 0.14 * tierSnow)
        
        var cap = Path()
        cap.move(to: apex)
        cap.addQuadCurve(
            to: rightEdge,
            control: CGPoint(x: (apex.x + rightEdge.x) * 0.5 + (rightEdge.x - apex.x) * 0.10, y: (apex.y + rightEdge.y) * 0.5)
        )
        cap.addCurve(
            to: leftEdge,
            control1: CGPoint(x: apex.x + (rightEdge.x - apex.x) * 0.35, y: apex.y + depthDrop * 1.45),
            control2: CGPoint(x: apex.x - (apex.x - leftEdge.x) * 0.35, y: apex.y + depthDrop * 1.15)
        )
        cap.addQuadCurve(
            to: apex,
            control: CGPoint(x: (apex.x + leftEdge.x) * 0.5 - (apex.x - leftEdge.x) * 0.10, y: (apex.y + leftEdge.y) * 0.5)
        )
        cap.closeSubpath()
        
        let capAlpha = (isDark ? 0.88 : 0.92) * min(1.0, 0.25 + 0.75 * tierSnow)
        context.fill(
            cap,
            with: .linearGradient(
                Gradient(colors: [snowMain.opacity(capAlpha), snowRim.opacity(capAlpha * 0.82)]),
                startPoint: apex,
                endPoint: CGPoint(x: apex.x, y: apex.y + depthDrop * 1.6)
            )
        )
        
        // 2. Scalloped snow tufts resting along bottom branch tips
        if tierSnow > 0.18 {
            let tuftStrength = min(1.0, (tierSnow - 0.18) / 0.82)
            let spanX = rightCorner.x - leftCorner.x
            let count = max(2, lobes)
            for i in 0..<count {
                let midX = leftCorner.x + spanX * ((Double(i) + 0.5) / Double(count))
                let tuftW = (spanX / Double(count)) * (0.38 + 0.24 * tuftStrength)
                let tuftH = (droop * 0.85) * (0.45 + 0.55 * tuftStrength)
                let rect = CGRect(
                    x: midX - tuftW * 0.5,
                    y: rightCorner.y - tuftH * 0.25,
                    width: tuftW,
                    height: tuftH
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(snowMain.opacity(capAlpha * 0.86))
                )
            }
        }
        
        // 3. Crisp icy sparkle glint when nicely snowed
        if tierSnow > 0.45 {
            let glintAlpha = (tierSnow - 0.45) * 0.55
            let glintPos = CGPoint(x: apex.x + (rightEdge.x - apex.x) * 0.22, y: apex.y + depthDrop * 0.42)
            context.fill(
                Path(ellipseIn: CGRect(x: glintPos.x - 1.5, y: glintPos.y - 1.5, width: 3.0, height: 3.0)),
                with: .color(Color.white.opacity(glintAlpha))
            )
        }
    }
    
    // MARK: - Helpers: Curved Garlands & Twinkling Lights
    private func drawGarlandsAndLights(
        context: inout GraphicsContext,
        baseX: Double,
        baseY: Double,
        treeHeight: Double,
        maxHalfWidth: Double,
        time: Double,
        isDark: Bool,
        isNight: Bool,
        isSnowing: Bool
    ) {
        let lightPalette: [Color] = [
            Color(hex: "FEF08A"), // warm white
            Color(hex: "F59E0B"), // gold
            Color(hex: "EF4444"), // ruby red
            Color(hex: "38BDF8"), // winter sky blue
            Color(hex: "10B981"), // emerald
            Color(hex: "FB7185")  // rose
        ]
        
        struct GarlandBand {
            let startFrac: Double
            let endFrac: Double
            let startSide: Double
            let endSide: Double
            let bulbCount: Int
        }
        let bands: [GarlandBand] = [
            GarlandBand(startFrac: 0.20, endFrac: 0.34, startSide: -0.78, endSide: 0.68, bulbCount: 8),
            GarlandBand(startFrac: 0.37, endFrac: 0.51, startSide: 0.64, endSide: -0.58, bulbCount: 7),
            GarlandBand(startFrac: 0.54, endFrac: 0.68, startSide: -0.46, endSide: 0.42, bulbCount: 6),
            GarlandBand(startFrac: 0.70, endFrac: 0.82, startSide: 0.30, endSide: -0.25, bulbCount: 5)
        ]
        
        var bulbGlobalIndex = 0
        for band in bands {
            let y1 = baseY - treeHeight * band.startFrac
            let y2 = baseY - treeHeight * band.endFrac
            let sway1 = windSway(heightFraction: band.startFrac, time: time, isSnowing: isSnowing)
            let sway2 = windSway(heightFraction: band.endFrac, time: time, isSnowing: isSnowing)
            let halfW1 = maxHalfWidth * (1.0 - band.startFrac * 0.90)
            let halfW2 = maxHalfWidth * (1.0 - band.endFrac * 0.90)
            
            let p1 = CGPoint(x: baseX + sway1 + band.startSide * halfW1, y: y1)
            let p2 = CGPoint(x: baseX + sway2 + band.endSide * halfW2, y: y2)
            let ctrl = CGPoint(
                x: (p1.x + p2.x) * 0.5,
                y: max(p1.y, p2.y) + treeHeight * 0.045
            )
            
            var strand = Path()
            strand.move(to: p1)
            strand.addQuadCurve(to: p2, control: ctrl)
            context.stroke(
                strand,
                with: .color(Color(hex: isNight ? "FDE68A" : "D97706").opacity(isNight ? 0.30 : 0.26)),
                style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
            )
            
            for b in 0..<band.bulbCount {
                let u = band.bulbCount > 1 ? Double(b) / Double(band.bulbCount - 1) : 0.5
                let inv = 1.0 - u
                let bx = inv * inv * p1.x + 2.0 * inv * u * ctrl.x + u * u * p2.x
                let by = inv * inv * p1.y + 2.0 * inv * u * ctrl.y + u * u * p2.y
                
                let freq = 1.4 + 1.8 * hash01(bulbGlobalIndex, 101)
                let phase = hash01(bulbGlobalIndex, 102) * .pi * 2.0
                let twinkle = 0.28 + 0.72 * pow(0.5 + 0.5 * sin(time * freq + phase), 1.6)
                let color = lightPalette[bulbGlobalIndex % lightPalette.count]
                
                let haloRadius = (isNight ? 11.5 : 8.5) * (0.65 + 0.55 * twinkle)
                let haloAlpha = (isNight ? (isDark ? 0.42 : 0.34) : (isDark ? 0.30 : 0.24)) * twinkle
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: bx - haloRadius,
                        y: by - haloRadius,
                        width: haloRadius * 2,
                        height: haloRadius * 2
                    )),
                    with: .radialGradient(
                        Gradient(stops: [
                            .init(color: color.opacity(haloAlpha), location: 0.0),
                            .init(color: color.opacity(haloAlpha * 0.30), location: 0.45),
                            .init(color: .clear, location: 1.0)
                        ]),
                        center: CGPoint(x: bx, y: by),
                        startRadius: 0,
                        endRadius: haloRadius
                    )
                )
                
                let bulbRadius = 2.4 + 0.8 * twinkle
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: bx - bulbRadius,
                        y: by - bulbRadius,
                        width: bulbRadius * 2,
                        height: bulbRadius * 2
                    )),
                    with: .color(color.opacity(0.60 + 0.40 * twinkle))
                )
                
                // Crisp hot white center on peak twinkle
                if twinkle > 0.65 {
                    let coreR = bulbRadius * 0.48
                    context.fill(
                        Path(ellipseIn: CGRect(x: bx - coreR, y: by - coreR, width: coreR * 2, height: coreR * 2)),
                        with: .color(Color.white.opacity((twinkle - 0.65) * 2.2))
                    )
                }
                
                bulbGlobalIndex += 1
            }
        }
    }
    
    // MARK: - Helpers: Glossy Baubles
    private func drawBaubles(
        context: inout GraphicsContext,
        baseX: Double,
        baseY: Double,
        treeHeight: Double,
        maxHalfWidth: Double,
        time: Double,
        isDark: Bool,
        isNight: Bool,
        isSnowing: Bool,
        snowAmount: Double
    ) {
        struct BaubleSpec {
            let heightFrac: Double
            let xRatio: Double
            let radiusScale: Double
            let color: Color
            let highlight: Color
        }
        let baubles: [BaubleSpec] = [
            BaubleSpec(heightFrac: 0.23, xRatio: -0.62, radiusScale: 1.05, color: Color(hex: "DC2626"), highlight: Color(hex: "FCA5A5")),
            BaubleSpec(heightFrac: 0.25, xRatio: -0.14, radiusScale: 1.15, color: Color(hex: "F59E0B"), highlight: Color(hex: "FDE68A")),
            BaubleSpec(heightFrac: 0.21, xRatio: 0.36, radiusScale: 1.00, color: Color(hex: "2563EB"), highlight: Color(hex: "93C5FD")),
            BaubleSpec(heightFrac: 0.29, xRatio: 0.66, radiusScale: 0.95, color: Color(hex: "E11D48"), highlight: Color(hex: "FDA4AF")),
            BaubleSpec(heightFrac: 0.40, xRatio: -0.48, radiusScale: 1.00, color: Color(hex: "FBBF24"), highlight: Color(hex: "FEF3C7")),
            BaubleSpec(heightFrac: 0.43, xRatio: 0.08, radiusScale: 1.10, color: Color(hex: "DC2626"), highlight: Color(hex: "FECACA")),
            BaubleSpec(heightFrac: 0.42, xRatio: 0.52, radiusScale: 0.92, color: Color(hex: "7C3AED"), highlight: Color(hex: "DDD6FE")),
            BaubleSpec(heightFrac: 0.56, xRatio: -0.44, radiusScale: 0.95, color: Color(hex: "38BDF8"), highlight: Color(hex: "E0F2FE")),
            BaubleSpec(heightFrac: 0.58, xRatio: 0.24, radiusScale: 1.02, color: Color(hex: "F59E0B"), highlight: Color(hex: "FEF08A")),
            BaubleSpec(heightFrac: 0.69, xRatio: -0.26, radiusScale: 0.90, color: Color(hex: "EF4444"), highlight: Color(hex: "FCA5A5")),
            BaubleSpec(heightFrac: 0.72, xRatio: 0.34, radiusScale: 0.88, color: Color(hex: "E2E8F0"), highlight: Color.white),
            BaubleSpec(heightFrac: 0.82, xRatio: -0.18, radiusScale: 0.82, color: Color(hex: "FBBF24"), highlight: Color(hex: "FEF9C3")),
            BaubleSpec(heightFrac: 0.84, xRatio: 0.16, radiusScale: 0.78, color: Color(hex: "2563EB"), highlight: Color(hex: "BFDBFE"))
        ]
        
        for (i, b) in baubles.enumerated() {
            let branchSway = windSway(heightFraction: b.heightFrac, time: time, isSnowing: isSnowing)
            let lagSway = sin(time * 1.3 + Double(i) * 0.9) * 1.1
            let halfW = maxHalfWidth * (1.0 - b.heightFrac * 0.92)
            let cx = baseX + branchSway + lagSway + b.xRatio * halfW
            let cy = baseY - treeHeight * b.heightFrac
            let radius = (treeHeight * 0.024) * b.radiusScale
            
            // Metallic ornament cap
            let capRect = CGRect(x: cx - radius * 0.34, y: cy - radius - radius * 0.26, width: radius * 0.68, height: radius * 0.32)
            context.fill(Path(roundedRect: capRect, cornerRadius: 1.0), with: .color(Color(hex: "FDE68A")))
            
            // Subtle drop shadow
            context.fill(
                Path(ellipseIn: CGRect(x: cx - radius + 1.2, y: cy - radius + 1.8, width: radius * 2, height: radius * 2)),
                with: .color(Color.black.opacity(isDark ? 0.34 : 0.20))
            )
            
            // Glossy sphere gradient
            let sphereRect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
            context.fill(
                Path(ellipseIn: sphereRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: b.highlight, location: 0.0),
                        .init(color: b.color, location: 0.55),
                        .init(color: Color.black.opacity(0.45), location: 1.0)
                    ]),
                    center: CGPoint(x: cx - radius * 0.28, y: cy - radius * 0.30),
                    startRadius: 0,
                    endRadius: radius * 1.15
                )
            )
            
            // Specular highlight dot
            let specR = radius * 0.26
            context.fill(
                Path(ellipseIn: CGRect(x: cx - radius * 0.48, y: cy - radius * 0.50, width: specR * 2, height: specR * 1.5)),
                with: .color(Color.white.opacity(isNight ? 0.72 : 0.85))
            )
            
            // Tiny snow tuft resting on top of the bauble when snow collects
            if snowAmount > 0.25 {
                let tuftAlpha = min(0.88, (snowAmount - 0.25) / 0.75)
                let tuftRect = CGRect(x: cx - radius * 0.70, y: cy - radius * 1.05, width: radius * 1.40, height: radius * 0.50)
                context.fill(
                    Path(ellipseIn: tuftRect),
                    with: .color(Color(hex: isNight ? "E0F2FE" : "FFFFFF").opacity(tuftAlpha))
                )
            }
        }
    }
    
    // MARK: - Helpers: Glowing appsdotmac Logo Star Topper
    private func drawAppsDotMacTopper(
        context: inout GraphicsContext,
        center: CGPoint,
        treeHeight: Double,
        tilt: Angle,
        time: Double,
        isDark: Bool,
        isNight: Bool
    ) {
        let pulse = 0.5 + 0.5 * sin(time * 1.8)
        let logoSize = min(44.0, max(30.0, treeHeight * 0.135))
        
        // Outer golden starlight halo
        let haloRadius = logoSize * (1.25 + 0.20 * pulse)
        let haloAlpha = (isNight ? 0.52 : (isDark ? 0.42 : 0.34)) * (0.82 + 0.18 * pulse)
        context.fill(
            Path(ellipseIn: CGRect(
                x: center.x - haloRadius,
                y: center.y - haloRadius,
                width: haloRadius * 2,
                height: haloRadius * 2
            )),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(hex: "FEF08A").opacity(haloAlpha), location: 0.0),
                    .init(color: Color(hex: "F59E0B").opacity(haloAlpha * 0.42), location: 0.45),
                    .init(color: .clear, location: 1.0)
                ]),
                center: center,
                startRadius: 0,
                endRadius: haloRadius
            )
        )
        
        // Rotating / shimmering 8-point starburst rays behind the appsdotmac logo
        let rotBase = time * 0.16
        for i in 0..<8 {
            let rayAngle = rotBase + Double(i) * (.pi / 4.0)
            let isMajor = i % 2 == 0
            let rayLen = logoSize * (isMajor ? (0.95 + 0.18 * pulse) : (0.62 + 0.12 * (1.0 - pulse)))
            let p1 = center
            let p2 = CGPoint(x: center.x + cos(rayAngle) * rayLen, y: center.y + sin(rayAngle) * rayLen)
            var rayPath = Path()
            rayPath.move(to: p1)
            rayPath.addLine(to: p2)
            let rayAlpha = (isNight ? 0.42 : 0.28) * (isMajor ? 1.0 : 0.65) * (0.75 + 0.25 * sin(time * 2.2 + Double(i)))
            context.stroke(
                rayPath,
                with: .linearGradient(
                    Gradient(colors: [Color(hex: "FEF9C3").opacity(rayAlpha), .clear]),
                    startPoint: p1,
                    endPoint: p2
                ),
                style: StrokeStyle(lineWidth: isMajor ? 2.0 : 1.2, lineCap: .round)
            )
        }
        
        // Crisp golden appsdotmac logo tilted gently with tree apex wind sway
        var topperCtx = context
        topperCtx.translateBy(x: center.x, y: center.y)
        topperCtx.rotate(by: tilt)
        
        let drawRect = CGRect(x: -logoSize * 0.5, y: -logoSize * 0.5, width: logoSize, height: logoSize)
        if let cgLogo = Self.goldenAppsDotMacLogo {
            topperCtx.draw(Image(decorative: cgLogo, scale: 1.0), in: drawRect)
        } else {
            // Vector fallback approximating the appsdotmac slanted AM. monogram
            var amPath = Path()
            amPath.move(to: CGPoint(x: -logoSize * 0.34, y: logoSize * 0.30))
            amPath.addLine(to: CGPoint(x: -logoSize * 0.08, y: -logoSize * 0.26))
            amPath.addLine(to: CGPoint(x: logoSize * 0.08, y: logoSize * 0.12))
            amPath.addLine(to: CGPoint(x: logoSize * 0.30, y: -logoSize * 0.32))
            amPath.addLine(to: CGPoint(x: logoSize * 0.32, y: -logoSize * 0.02))
            topperCtx.stroke(
                amPath,
                with: .color(Color(hex: "FDE047")),
                style: StrokeStyle(lineWidth: logoSize * 0.14, lineCap: .round, lineJoin: .round)
            )
            let dotR = logoSize * 0.095
            topperCtx.fill(
                Path(ellipseIn: CGRect(x: logoSize * 0.28 - dotR, y: logoSize * 0.22 - dotR, width: dotR * 2, height: dotR * 2)),
                with: .color(Color(hex: "F59E0B"))
            )
        }
    }
    
    private func hash01(_ index: Int, _ salt: Int) -> Double {
        let raw = sin(Double(index) * 12.9898 + Double(salt) * 78.233) * 43758.5453123
        return raw - floor(raw)
    }
}
