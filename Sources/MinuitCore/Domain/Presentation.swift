import Foundation

/// Salutation selon l'heure locale (« Bonjour », « Bon après-midi », « Bonsoir », « Bonne nuit »).
public enum Greeting {
    public static func text(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        switch calendar.component(.hour, from: date) {
        case 5..<12: return "Bonjour"
        case 12..<18: return "Bon après-midi"
        case 18..<23: return "Bonsoir"
        default: return "Bonne nuit"
        }
    }
}

/// Temps restant d'un programme en cours (« Encore 41 min », « Encore 1 h 26 »).
public enum RemainingTime {
    /// `nil` si le programme est terminé.
    public static func label(until end: Date, from now: Date) -> String? {
        let seconds = end.timeIntervalSince(now)
        guard seconds > 0 else { return nil }
        let minutes = Int((seconds / 60).rounded(.down))
        if minutes < 1 { return "Se termine" }
        if minutes < 60 { return "Encore \(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "Encore \(minutes / 60) h" : "Encore \(minutes / 60) h \(rest < 10 ? "0" : "")\(rest)"
    }
}

/// Qualité annoncée par le nom de la chaîne (« TF1 FHD », « Canal+ 4K », « M6 ᴴᴰ »).
/// Indication seulement : la résolution réelle n'est connue qu'à la lecture.
public enum QualityBadge: String, Sendable, Hashable, CaseIterable {
    case uhd = "4K"
    case fhd = "FHD"
    case hd = "HD"
    case sd = "SD"

    /// Exposants Unicode utilisés par certains fournisseurs (ᴴᴰ, ᵁᴴᴰ, ᶠᴴᴰ), en lettres.
    static func expandingSuperscripts(_ name: String) -> String {
        var text = name
        for (from, to) in [("ᵁᴴᴰ", " UHD"), ("ᶠᴴᴰ", " FHD"), ("ᴴᴰ", " HD"), ("ˢᴰ", " SD")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        return text
    }

    public static func parse(_ channelName: String) -> QualityBadge? {
        let tokens = expandingSuperscripts(channelName).uppercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "+" })
            .map(String.init)
        let set = Set(tokens)
        if set.contains("4K") || set.contains("UHD") || set.contains("2160P") || set.contains("2160") { return .uhd }
        if set.contains("FHD") || set.contains("1080P") || set.contains("1080") || set.contains("1080I") { return .fhd }
        if set.contains("HD") || set.contains("720P") || set.contains("720") { return .hd }
        if set.contains("SD") || set.contains("576P") || set.contains("480P") { return .sd }
        return nil
    }
}

/// Style de la tuile d'un logo de chaîne, déduit de statistiques de pixels.
///
/// Principe : la tuile reprend la couleur de fond du logo quand il en a une (bords opaques
/// et homogènes) ; pour un logo détouré, la tuile contraste avec le contenu du logo
/// (logo clair → tuile sombre, logo sombre → tuile claire).
public enum LogoTile {
    public struct RGB: Equatable, Sendable {
        public var r: Double
        public var g: Double
        public var b: Double
        public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }

        /// Luminance relative (0…1), pondération Rec. 709.
        public var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }
    }

    public struct Statistics: Sendable {
        /// Part des pixels du bord qui sont opaques (0…1).
        public var edgeOpacity: Double
        /// Couleur moyenne des pixels opaques du bord.
        public var edgeColor: RGB
        /// Écart moyen des pixels de bord à leur moyenne (0 = uni).
        public var edgeVariance: Double
        /// Luminance moyenne des pixels opaques de tout le logo.
        public var contentLuminance: Double
        /// Écart moyen des pixels opaques à leur couleur moyenne (0 = une seule couleur).
        public var contentSpread: Double

        public init(edgeOpacity: Double, edgeColor: RGB, edgeVariance: Double, contentLuminance: Double, contentSpread: Double = 1) {
            self.edgeOpacity = edgeOpacity
            self.edgeColor = edgeColor
            self.edgeVariance = edgeVariance
            self.contentLuminance = contentLuminance
            self.contentSpread = contentSpread
        }
    }

    public enum Style: Equatable, Sendable {
        /// Fond du logo prolongé dans la tuile.
        case solid(RGB)
        /// Logo détouré clair : tuile sombre.
        case dark
        /// Logo détouré sombre : tuile claire.
        case light
    }

    public static func style(for stats: Statistics) -> Style {
        if stats.edgeOpacity >= 0.85 && stats.edgeVariance <= 0.08 {
            return .solid(stats.edgeColor)
        }
        return stats.contentLuminance >= 0.6 ? .dark : .light
    }

    /// Logo détouré sombre et d'une seule couleur : illisible sur le fond noir, il peut être
    /// dessiné en ivoire sans perdre sa forme. Un logo à plusieurs couleurs garde les siennes.
    public static func canBeTinted(_ stats: Statistics) -> Bool {
        style(for: stats) == .light && stats.edgeOpacity < 0.85 && stats.contentSpread <= 0.12
    }
}

/// Couleur d'une chaîne quand son programme n'a pas d'image : sobre, assez sombre pour un logo
/// ivoire, et toujours la même d'un écran et d'un lancement à l'autre.
public enum ChannelColor {
    /// Teintes de la direction artistique (bordeaux, sapin, prune, olive des maquettes) et leurs voisines.
    public static let palette: [LogoTile.RGB] = [0x620010, 0x24594A, 0x5C2835, 0x515E19, 0x1F4A5C,
                                                 0x8E2F1C, 0x6A4714, 0x3E3A5E, 0x74402A, 0x2F4F33].map { hex in
        LogoTile.RGB(r: Double((hex >> 16) & 0xFF) / 255, g: Double((hex >> 8) & 0xFF) / 255, b: Double(hex & 0xFF) / 255)
    }

    /// Même couleur pour toutes les versions d'une chaîne (HD, FHD, 4K).
    public static func color(for name: String) -> LogoTile.RGB {
        let key = ChannelVariants.key(for: name) ?? SearchNormalizer.normalize(name)
        // FNV-1a : `Hasher` change à chaque lancement.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return palette[Int((hash >> 32) % UInt64(palette.count))]
    }
}
