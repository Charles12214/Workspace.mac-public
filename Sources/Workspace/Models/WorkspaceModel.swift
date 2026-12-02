import SwiftUI
import Foundation

// MARK: - App Category
public enum AppCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case all = "All Apps"
    case intelligence = "AI & Research"
    case productivity = "Productivity"
    case communication = "Communication"
    case notesAndTasks = "Notes & Tasks"
    case storageAndAdmin = "Storage & Admin"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .intelligence: return "sparkles"
        case .productivity: return "doc.text.fill"
        case .communication: return "bubble.left.and.bubble.right.fill"
        case .notesAndTasks: return "checklist"
        case .storageAndAdmin: return "externaldrive.fill"
        }
    }
}

// MARK: - Workspace App Item
public struct WorkspaceAppItem: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: AppCategory
    public let appDescription: String
    public let urlString: String
    public let newDocUrlString: String?
    public let iconSymbol: String
    public let colorHex: String
    public let secondaryColorHex: String
    public var isPinned: Bool
    public var lastUsed: Date?
    public var launchCount: Int
    
    public var url: URL {
        URL(string: urlString) ?? URL(string: "https://workspace.google.com")!
    }
    
    public func resolvedUrl(for email: String = "") -> URL {
        return url
    }
    
    public var newDocUrl: URL? {
        guard let s = newDocUrlString else { return nil }
        return URL(string: s)
    }
    
    public var primaryColor: Color {
        Color(hex: colorHex)
    }
    
    public var secondaryColor: Color {
        Color(hex: secondaryColorHex)
    }
    
    public init(
        id: String,
        name: String,
        category: AppCategory,
        appDescription: String,
        urlString: String,
        newDocUrlString: String? = nil,
        iconSymbol: String,
        colorHex: String,
        secondaryColorHex: String,
        isPinned: Bool = false,
        lastUsed: Date? = nil,
        launchCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.appDescription = appDescription
        self.urlString = urlString
        self.newDocUrlString = newDocUrlString
        self.iconSymbol = iconSymbol
        self.colorHex = colorHex
        self.secondaryColorHex = secondaryColorHex
        self.isPinned = isPinned
        self.lastUsed = lastUsed
        self.launchCount = launchCount
    }
}

// MARK: - Subscription Tier
public enum SubscriptionTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case aiPlus = "Google AI Plus"
    case aiPro = "Google AI Pro"
    case aiUltra = "Google AI Ultra"
    case workspaceEnterprise = "Workspace Enterprise"
    case workspaceBusiness = "Workspace Business"
    case standard = "Personal (Free)"
    
    public var id: String { rawValue }
    
    public var isAiTier: Bool {
        switch self {
        case .aiPlus, .aiPro, .aiUltra: return true
        default: return false
        }
    }
    
    public var badgeLabel: String {
        switch self {
        case .aiPlus: return "Plus"
        case .aiPro: return "Pro"
        case .aiUltra: return "Ultra"
        case .workspaceEnterprise: return "Enterprise"
        case .workspaceBusiness: return "Business"
        case .standard: return "Free"
        }
    }
    
    public var badgeGradient: [Color] {
        switch self {
        case .aiPlus:
            return [Color(hex: "8B5CF6"), Color(hex: "3B82F6")]
        case .aiPro:
            return [Color(hex: "8B5CF6"), Color(hex: "00A4F9")]
        case .aiUltra:
            return [Color(hex: "C4B5FD"), Color(hex: "8B5CF6"), Color(hex: "00A4F9")]
        case .workspaceEnterprise:
            return [Color(hex: "1A73E8"), Color(hex: "0D47A1")]
        case .workspaceBusiness:
            return [Color(hex: "34A853"), Color(hex: "0F9D58")]
        case .standard:
            return [Color(hex: "5F6368"), Color(hex: "80868B")]
        }
    }
    
    public func summaryText(name: String) -> String {
        return "\(name), your Google Workspace is ready!"
    }
}

// MARK: - App Viewing Layout Mode
public enum AppViewMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case everything = "Everything"
    case essentials = "Essentials"
    case minimalist = "Minimalist"
    case separated = "Separated Apps"
    
    public var id: String { rawValue }
    
    public var description: String {
        switch self {
        case .everything: return "Sidebar and top bar visible"
        case .essentials: return "Top bar only (manual sidebar toggle)"
        case .minimalist: return "Fullscreen immersion with top-middle hover bar"
        case .separated: return "Automatically opens apps in standalone separated windows"
        }
    }
}

// MARK: - Recent Document Item ("Continue where you left off")
public struct RecentDocumentItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String { documentUrl }
    public var appId: String             // e.g. "docs"
    public var appName: String           // e.g. "Google Docs"
    public var documentTitle: String     // e.g. "Music Tech Book Y12"
    public var documentUrl: String       // e.g. "https://docs.google.com/document/d/.../edit"
    public var lastOpened: Date
    
    public init(
        appId: String,
        appName: String,
        documentTitle: String,
        documentUrl: String,
        lastOpened: Date = Date()
    ) {
        self.appId = appId
        self.appName = appName
        self.documentTitle = documentTitle
        self.documentUrl = documentUrl
        self.lastOpened = lastOpened
    }
}

// MARK: - User Profile
public struct UserProfile: Codable, Equatable, Sendable, Identifiable {
    public var id: String {
        accountId
    }
    public var accountId: String
    public var dataStoreUuid: UUID
    public var accountLabel: String
    public var name: String
    public var firstName: String
    public var lastName: String
    public var nickname: String
    public var useNickname: Bool
    public var email: String
    public var avatarUrl: String?
    public var avatarImageData: Data?
    public var tier: SubscriptionTier
    public var isLoggedIn: Bool
    public var hasPasskey: Bool
    
    public init(
        accountId: String = UUID().uuidString,
        dataStoreUuid: UUID = UUID(),
        accountLabel: String = "Personal",
        name: String,
        firstName: String = "",
        lastName: String = "",
        nickname: String = "",
        useNickname: Bool = false,
        email: String,
        avatarUrl: String? = nil,
        avatarImageData: Data? = nil,
        tier: SubscriptionTier = .aiPro,
        isLoggedIn: Bool = true,
        hasPasskey: Bool = false
    ) {
        self.accountId = accountId
        self.dataStoreUuid = dataStoreUuid
        self.accountLabel = accountLabel
        self.name = name
        self.firstName = firstName
        self.lastName = lastName
        self.nickname = nickname
        self.useNickname = useNickname
        self.email = email
        self.avatarUrl = avatarUrl
        self.avatarImageData = avatarImageData
        self.tier = tier
        self.isLoggedIn = isLoggedIn
        self.hasPasskey = hasPasskey
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.accountId = try container.decodeIfPresent(String.self, forKey: .accountId) ?? UUID().uuidString
        self.dataStoreUuid = try container.decodeIfPresent(UUID.self, forKey: .dataStoreUuid) ?? UUID()
        self.accountLabel = try container.decodeIfPresent(String.self, forKey: .accountLabel) ?? "Account"
        self.name = try container.decode(String.self, forKey: .name)
        self.firstName = try container.decodeIfPresent(String.self, forKey: .firstName) ?? ""
        self.lastName = try container.decodeIfPresent(String.self, forKey: .lastName) ?? ""
        self.nickname = try container.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        self.useNickname = try container.decodeIfPresent(Bool.self, forKey: .useNickname) ?? false
        self.email = try container.decode(String.self, forKey: .email)
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: .avatarUrl)
        self.avatarImageData = try container.decodeIfPresent(Data.self, forKey: .avatarImageData)
        self.tier = try container.decodeIfPresent(SubscriptionTier.self, forKey: .tier) ?? .aiPro
        self.isLoggedIn = try container.decodeIfPresent(Bool.self, forKey: .isLoggedIn) ?? true
        self.hasPasskey = try container.decodeIfPresent(Bool.self, forKey: .hasPasskey) ?? false
    }
    
    public var displayName: String {
        let full = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        if !full.isEmpty { return full }
        if !name.isEmpty { return name }
        return "Workspace User"
    }
    
    public var greetingName: String {
        if useNickname && !nickname.trimmingCharacters(in: .whitespaces).isEmpty {
            return nickname.trimmingCharacters(in: .whitespaces)
        }
        if !firstName.trimmingCharacters(in: .whitespaces).isEmpty {
            return firstName.trimmingCharacters(in: .whitespaces)
        }
        let parts = name.split(separator: " ")
        if let first = parts.first, !first.isEmpty {
            return String(first)
        }
        return name.isEmpty ? "Friend" : name
    }
    
    public static func loadDefaultAvatarData() -> Data? {
        return nil
    }
    
    public static let `default` = UserProfile(
        name: "",
        firstName: "",
        lastName: "",
        nickname: "",
        useNickname: false,
        email: "",
        avatarUrl: nil,
        avatarImageData: nil,
        tier: .standard,
        isLoggedIn: false,
        hasPasskey: false
    )
    
    public static let empty = UserProfile(
        name: "",
        firstName: "",
        lastName: "",
        nickname: "",
        useNickname: false,
        email: "",
        avatarUrl: nil,
        avatarImageData: nil,
        tier: .standard,
        isLoggedIn: false,
        hasPasskey: false
    )
}

// MARK: - Workspace Multi-Window Group
public struct WorkspaceGroup: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var appIds: [String]
    public var createdAt: Date
    public var updatedAt: Date
    
    public init(
        id: String = UUID().uuidString,
        name: String,
        appIds: [String],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.appIds = appIds
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Appearance Mode
public enum AppearanceMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case light = "Light"
    case dark = "Dark"
    case auto = "Auto"
    
    public var id: String { rawValue }
    
    @MainActor
    public static var currentSystemColorScheme: ColorScheme {
        let match = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua ? .dark : .light
    }
    
    @MainActor
    public var resolvedColorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .auto: return Self.currentSystemColorScheme
        }
    }
    
    @MainActor
    public var colorScheme: ColorScheme? {
        resolvedColorScheme
    }
}

// MARK: - Dynamic Home Screen Weather Atmosphere Mode
public enum WeatherAtmosphereMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto = "Auto (Live Weather)"
    case clear = "Clear Glow"
    case foggy = "Foggy & Cloudy"
    case rain = "Rain Droplets"
    case thunderstorm = "Thunderstorm"
    case snow = "Snowing"
    case frosty = "Frosty Crystals"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .auto: return "sparkles"
        case .clear: return "sun.max.fill"
        case .foggy: return "cloud.fog.fill"
        case .rain: return "cloud.rain.fill"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .snow: return "snowflake"
        case .frosty: return "thermometer.snowflake"
        }
    }
}

// MARK: - Dynamic Home Screen Weather Day/Night Mode
public enum WeatherTimeOfDayMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto = "Auto (7 PM)"
    case day = "Day"
    case night = "Night"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .auto: return "clock.fill"
        case .day: return "sun.max.fill"
        case .night: return "moon.stars.fill"
        }
    }
}

// MARK: - Color Hex Extension
extension Color {
    public init(hex: String) {
        let cleanHex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleanHex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleanHex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 66, 133, 244)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
