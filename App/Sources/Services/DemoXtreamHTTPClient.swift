import Foundation
import MinuitCore

/// Mode démonstration / tests d'interface (argument de lancement `-uitest`).
///
/// Simule un serveur Xtream avec des chaînes **inventées** et un guide calculé autour de
/// l'heure courante. Aucun compte, aucun réseau : sert aux tests d'interface sur simulateur
/// (CI) pour reproduire les parcours (ouvrir une chaîne, zapper, revenir) sans fournisseur.
enum DemoMode {
    static let isEnabled = ProcessInfo.processInfo.arguments.contains("-uitest")

    static let credentials = XtreamCredentials(
        server: ServerAddress(scheme: .http, host: "demo.minuit.invalid"),
        username: "demo",
        password: "demo-pass"
    )

    /// Vidéo locale lue à la place des flux (fichier embarqué dans l'application).
    /// Vidéo muette : sur les Mac de Codemagic, sans sortie audio, le rendu audio du système ne
    /// répond pas et bloque le fil principal (AetherEngine, chemin logiciel du simulateur).
    static var mediaURL: URL? {
        Bundle.main.url(forResource: "demo-h264", withExtension: "mp4")
            ?? Bundle.main.url(forResource: "demo-h264", withExtension: "mp4", subdirectory: "TestMedia")
    }

    /// Images de démonstration : dessinées pour les captures d'écran et embarquées ; leur
    /// adresse (serveur fictif) est remplacée par le fichier local. Hors démonstration : inchangée.
    static func assetURL(for url: URL) -> URL {
        guard isEnabled, url.host == credentials.server.host else { return url }
        let file = url.lastPathComponent
        return Bundle.main.url(forResource: file, withExtension: nil)
            ?? Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "TestMedia") ?? url
    }
}

final class DemoXtreamHTTPClient: HTTPClient {
    struct DemoChannel {
        let id: Int, name: String, category: String, archiveDays: Int
        var logo: String? = nil
    }

    static let categories: [(id: String, name: String)] = [
        ("1", "Généralistes"), ("2", "Information"), ("3", "Sport"), ("4", "Cinéma"), ("5", "Jeunesse"),
    ]

    static let channels: [DemoChannel] = [
        .init(id: 101, name: "Aurore 1 HD", category: "1", archiveDays: 7),
        .init(id: 102, name: "Horizon FHD", category: "1", archiveDays: 3, logo: "horizon"),
        .init(id: 103, name: "Canal Lune", category: "1", archiveDays: 0, logo: "lune"),
        .init(id: 201, name: "Minuit Info HD", category: "2", archiveDays: 2, logo: "info"),
        .init(id: 202, name: "Météo Nuit", category: "2", archiveDays: 0),
        .init(id: 301, name: "Stade 4K", category: "3", archiveDays: 1, logo: "stade"),
        .init(id: 302, name: "Arena Sport HD", category: "3", archiveDays: 0, logo: "arena"),
        .init(id: 303, name: "Grand Court", category: "3", archiveDays: 0),
        .init(id: 401, name: "Ciné Étoile FHD", category: "4", archiveDays: 7, logo: "etoile"),
        .init(id: 402, name: "Classiques", category: "4", archiveDays: 0),
        .init(id: 501, name: "Petit Phare", category: "5", archiveDays: 0),
    ]

    static let titles = ["Le Journal", "Grand Format", "La Nuit des Étoiles", "Magazine du Soir", "Match en direct",
                         "Documentaire : Les Marées", "Film : Le Phare", "Dessins animés", "Météo", "Débat",
                         "Les Grandes Traversées : de la mer du Nord aux îles Lofoten"]

    /// Images des programmes et des films ; les titres absents montrent les replis sans image.
    static let artwork: [String: String] = [
        "Le Journal": "info", "Grand Format": "mont", "La Nuit des Étoiles": "etoiles", "Match en direct": "stade",
        "Documentaire : Les Marées": "foret", "Film : Le Phare": "phare",
    ]

    /// Programmes de durées variées (30 à 90 min), de -6 h à +12 h environ, un en cours.
    static func slots(channel id: Int) -> [(index: Int, start: Int, stop: Int, title: String)] {
        let minutes = [60, 30, 90, 45, 75]
        var start = Int(Date().timeIntervalSince1970) / 3600 * 3600 - 6 * 3600
        return (0..<18).map { index in
            let stop = start + minutes[(id + index) % minutes.count] * 60
            defer { start = stop }
            return (index, start, stop, titles[(id + index) % titles.count])
        }
    }

    static func imageURL(_ name: String) -> String { "http://demo.minuit.invalid/\(name)" }

    static let summary = "Sur une île battue par les vents, un gardien solitaire découvre que sa lampe guide autre chose que des bateaux."

    func send(_ request: HTTPRequest) async throws(TransportError) -> HTTPResponse {
        let components = URLComponents(url: request.url, resolvingAgainstBaseURL: false)
        let action = components?.queryItems?.first { $0.name == "action" }?.value
        let streamID = components?.queryItems?.first { $0.name == "stream_id" }?.value.flatMap(Int.init)
        let path = request.url.path
        try? await Task.sleep(nanoseconds: 80_000_000)

        if path.contains("timeshift") {
            // Archive « lisible » : paquets MPEG-TS factices (le sondage les reconnaît).
            var data = Data(repeating: 0xFF, count: 188 * 22)
            for offset in stride(from: 0, to: data.count, by: 188) { data[offset] = 0x47 }
            return HTTPResponse(statusCode: 200, headers: ["Content-Type": "video/mp2t"], body: data)
        }
        if path.hasSuffix("xmltv.php") {
            return json(Self.xmltv())
        }
        switch action {
        case nil: return json(Self.authJSON())
        case "get_live_categories": return json(Self.categoriesJSON())
        case "get_live_streams": return json(Self.streamsJSON())
        case "get_short_epg", "get_simple_data_table": return json(Self.epgJSON(streamID: streamID ?? 0))
        case "get_vod_categories", "get_series_categories":
            return json(#"[{"category_id":"60","category_name":"Démonstration","parent_id":0},{"category_id":"61","category_name":"Cinéma d'aventure","parent_id":0}]"#)
        case "get_vod_streams": return json(Self.moviesJSON)
        case "get_vod_info":
            return json(#"{"info":{"plot":"Deux sœurs traversent le désert à pied pour retrouver l’observatoire de leur enfance.","genre":"Aventure","director":"Louise Vernay","cast":"Alice Sorel, Marc Delmas","duration_secs":6720,"backdrop_path":["http://demo.minuit.invalid/demo-art-etoiles.jpg"]},"movie_data":{"container_extension":"mp4"}}"#)
        case "get_series": return json(Self.seriesJSON)
        case "get_series_info": return json(Self.seriesInfoJSON)
        default: return HTTPResponse(statusCode: 404, body: Data())
        }
    }

    // Films et séries inventés ; « Marées d'hiver » n'a pas d'affiche (repli avec titre).
    static let moviesJSON: String = {
        let movies: [(name: String, art: String?)] = [
            ("Le Phare (2019)", "phare"), ("Marées d'hiver", nil), ("La Nuit des Étoiles", "etoiles"), ("Haute Neige", "mont"),
            ("Sous la canopée", "foret"), ("La Mélancolie des petites gares de campagne", nil), ("Cap Sud", "phare"),
            ("Le Dernier Quai", "stade"), ("Les Silences", "foret"),
        ]
        return "[" + movies.enumerated().map { index, movie in
            "{\"stream_id\":\(9001 + index),\"name\":\"\(movie.name)\",\"stream_type\":\"movie\",\"category_id\":\"\(60 + index % 2)\","
            + "\"container_extension\":\"mp4\",\"added\":\"\(1_700_000_300 - index)\",\"rating\":\"7.2\","
            + "\"stream_icon\":\"\(movie.art.map { imageURL("demo-art-\($0).jpg") } ?? "")\"}"
        }.joined(separator: ",") + "]"
    }()

    static let seriesJSON = #"""
    [{"series_id":77,"name":"L'Île (2021)","category_id":"60","cover":"http://demo.minuit.invalid/demo-art-mont.jpg","backdrop_path":["http://demo.minuit.invalid/demo-art-mont.jpg"],"plot":"Série de démonstration.","last_modified":"1700000400"}]
    """#

    static let seriesInfoJSON = #"""
    {"seasons":[{"season_number":1,"name":"Saison 1"},{"season_number":2,"name":"Saison 2"}],"info":{"plot":"Série de démonstration."},
     "episodes":{"1":[{"id":"7701","episode_num":1,"title":"L'Île - S01E01 - Arrivée","container_extension":"mp4","info":{"duration_secs":60}},
                      {"id":"7702","episode_num":2,"title":"L'Île - S01E02 - Tempête","container_extension":"mp4","info":{"duration_secs":60}}],
                 "2":[{"id":"7703","episode_num":1,"title":"L'Île - S02E01 - Retour","container_extension":"mp4","info":[]}]}}
    """#

    private func json(_ text: String) -> HTTPResponse {
        HTTPResponse(statusCode: 200, headers: ["Content-Type": "application/json"], body: Data(text.utf8))
    }

    static func authJSON() -> String {
        let now = Int(Date().timeIntervalSince1970)
        return """
        {"user_info":{"username":"demo","auth":1,"status":"Active","exp_date":"\(now + 365 * 86_400)","is_trial":"0",
        "active_cons":"0","max_connections":"2","allowed_output_formats":["m3u8","ts"]},
        "server_info":{"url":"demo.minuit.invalid","port":"80","https_port":"","timezone":"Europe/Paris","timestamp_now":\(now)}}
        """
    }

    static func categoriesJSON() -> String {
        "[" + categories.map { "{\"category_id\":\"\($0.id)\",\"category_name\":\"\($0.name)\",\"parent_id\":0}" }.joined(separator: ",") + "]"
    }

    static func streamsJSON() -> String {
        "[" + channels.enumerated().map { index, c in
            "{\"num\":\(index + 1),\"name\":\"\(c.name)\",\"stream_type\":\"live\",\"stream_id\":\(c.id),\"stream_icon\":\"\(c.logo.map { imageURL("demo-logo-\($0).png") } ?? "")\","
            + "\"epg_channel_id\":\"demo.\(c.id)\",\"category_id\":\"\(c.category)\",\"tv_archive\":\(c.archiveDays > 0 ? 1 : 0),"
            + "\"tv_archive_duration\":\(c.archiveDays)}"
        }.joined(separator: ",") + "]"
    }

    /// Guide XMLTV : mêmes programmes, avec leurs images (que l'API Xtream ne donne pas).
    static func xmltv() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMddHHmmss '+0000'"
        var body = ""
        for channel in channels {
            for slot in slots(channel: channel.id) {
                let icon = artwork[slot.title].map { "<icon src=\"\(imageURL("demo-art-\($0).jpg"))\"/>" } ?? ""
                body += "<programme channel=\"demo.\(channel.id)\" start=\"\(formatter.string(from: Date(timeIntervalSince1970: Double(slot.start))))\" "
                    + "stop=\"\(formatter.string(from: Date(timeIntervalSince1970: Double(slot.stop))))\"><title>\(slot.title)</title><desc>\(summary)</desc>"
                    + "<category>Documentaire</category>\(icon)</programme>"
            }
        }
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?><tv>\(body)</tv>"
    }

    static func epgJSON(streamID: Int) -> String {
        let now = Int(Date().timeIntervalSince1970)
        let summary = Data(Self.summary.utf8).base64EncodedString()
        let items = slots(channel: streamID).map { slot in
            "{\"id\":\"\(slot.index)\",\"title\":\"\(Data(slot.title.utf8).base64EncodedString())\",\"description\":\"\(summary)\","
            + "\"start_timestamp\":\"\(slot.start)\",\"stop_timestamp\":\"\(slot.stop)\",\"has_archive\":\(slot.stop <= now ? 1 : 0)}"
        }
        return "{\"epg_listings\":[" + items.joined(separator: ",") + "]}"
    }
}
