// MockServer.swift — simulator tests only (Debug builds; never in the installed app).
// Answers sign-in and the helper the way the real ones answer, with made-up golfers.
#if DEBUG
import Foundation

final class MockServer: URLProtocol {
    static var args: [String] { ProcessInfo.processInfo.arguments }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    private var stopped = false
    override func stopLoading() { stopped = true }

    override func startLoading() {
        let url = request.url?.absoluteString ?? ""
        let path = request.url?.path ?? ""
        var status = 200
        var body = "{}"
        if url.contains("accounts:signInWithPassword") {
            let sent = Self.bodyOf(request)
            if (sent["password"] as? String) == "right-password" {
                body = #"{"idToken":"id-1","refreshToken":"refresh-1","expiresIn":"3600"}"#
            } else {
                status = 400
                body = #"{"error":{"message":"INVALID_LOGIN_CREDENTIALS"}}"#
            }
        } else if url.contains("securetoken.googleapis.com") {
            body = #"{"id_token":"id-2","refresh_token":"refresh-1","expires_in":"3600"}"#
        } else if Self.args.contains("-mock-not-owner") && path.hasPrefix("/console/") {
            status = 403
            body = #"{"error":"OWNER_ONLY"}"#
        } else {
            switch path {
            case "/console/people": body = Self.people
            case "/console/downloads": body = Self.downloads
            case "/console/marker": body = Self.marker
            case "/console/appstore": body = Self.appStore
            case "/console/cloudflare": body = Self.cloudflare
            case "/console/cronjobs": body = Self.cronJobs
            case "/console/launcher": body = Self.launcher
            case "/console/projects": body = #"{"projects":[{"id":"fidunio-fef13","name":"FIDUNIO"},{"id":"scorecard-f41b8","name":"The Scorecard"}]}"#
            case "/console/cloud":
                let project = Self.bodyOf(request)["project"] as? String ?? ""
                body = project == "fidunio-fef13" ? Self.cloudBusy : Self.cloudQuiet
            default: status = 404; body = #"{"error":"NOT_FOUND"}"#
            }
        }
        let res = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                                  headerFields: ["Content-Type": "application/json"])!
        // Answer after a short wait, like the real network (a refresh that is cut short
        // while waiting shows up in the tests, as it did on Willy's iPhone).
        let delay: Double = path.hasPrefix("/console/") ? 0.8 : 0.2
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, !self.stopped else { return }
            self.client?.urlProtocol(self, didReceive: res, cacheStoragePolicy: .notAllowed)
            self.client?.urlProtocol(self, didLoad: Data(body.utf8))
            self.client?.urlProtocolDidFinishLoading(self)
        }
    }

    private static func bodyOf(_ r: URLRequest) -> [String: Any] {
        var data = r.httpBody
        if data == nil, let s = r.httpBodyStream {
            s.open(); defer { s.close() }
            var d = Data(); var buf = [UInt8](repeating: 0, count: 4096)
            while s.hasBytesAvailable { let n = s.read(&buf, maxLength: buf.count); if n <= 0 { break }; d.append(buf, count: n) }
            data = d
        }
        guard let data else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    private static var now: String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date().addingTimeInterval(-600))
    }

    static var people: String { """
    {"publicMembers":3,"people":4,"seenToday":1,"seen7":2,"notSeen":1,"lastSeen":[
     {"name":"Test Golfer One","groups":["Golfing Buddies","Public group"],"lastSeen":"\(now)"},
     {"name":"Test Golfer Two","groups":["Public group"],"lastSeen":"2026-11-20T14:00:00.000Z"},
     {"name":"Test Golfer Three","groups":["Public group"],"lastSeen":null}]}
    """ }

    static let downloads = """
    {"today":"2026-12-03","yesterday":"2026-12-02","apps":[
     {"app":"FIDUNIO","today":1,"yesterday":2,"total":40},
     {"app":"The Marker","today":3,"yesterday":0,"total":1200}],
     "totals":{"today":4,"yesterday":2,"total":1240}}
    """

    static let marker = """
    {"today":{"day":"2026-12-03","setups":5,"signedIn":4,"guests":1,"cardsPosted":2,"courses":[{"name":"Test Golf Club","cardsPosted":2,"searchedPicks":0}]},
     "yesterday":{"day":"2026-12-02","setups":7,"signedIn":6,"guests":1,"cardsPosted":3,"courses":[]},
     "lifetime":{"setups":12,"signedIn":10,"guests":2,"cardsPosted":5},"countedSince":"2026-12-01"}
    """

    /// 30 days ending yesterday; Fairpot 1 a day plus 5 on the last day, The Marker 2 on the last day.
    static var appStore: String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "UTC")
        let days = (0..<30).map { f.string(from: Date().addingTimeInterval(Double($0 - 30) * 86400)) }
        func series(_ v: (Int) -> Int) -> String { days.enumerated().map { #"{"day":"\#($0.element)","downloads":\#(v($0.offset))}"# }.joined(separator: ",") }
        let fair = series { $0 == 29 ? 6 : 1 }, marker = series { $0 == 29 ? 2 : 0 }, all = series { $0 == 29 ? 8 : 1 }
        return """
        {"ready":true,"latestDay":"\(days[29])","updatedAt":"2026-12-03T13:30:00Z","daysKept":365,
         "note":"Apple last checked 10:52 am: Dec 3 not ready yet. Next try within the hour.",
         "totals":{"latest":8,"days7":14,"days30":37,"year":120},"daily":[\(all)],
         "apps":[{"id":"111","name":"Fairpot","latest":6,"days7":12,"days30":35,"year":110,"updates30":4,"daily":[\(fair)],
                  "countries30":[{"code":"CA","downloads":30},{"code":"PH","downloads":5}],
                  "countriesYear":[{"code":"CA","downloads":80},{"code":"PH","downloads":20},{"code":"US","downloads":10}]},
                 {"id":"222","name":"The Marker: Golf Scorecard","latest":2,"days7":2,"days30":2,"year":10,"updates30":0,"daily":[\(marker)],
                  "countries30":[{"code":"CA","downloads":2}],"countriesYear":[{"code":"CA","downloads":10}]}]}
        """
    }

    static var cronJobs: String {
        let f = ISO8601DateFormatter()
        let ago = f.string(from: Date().addingTimeInterval(-3600)), next = f.string(from: Date().addingTimeInterval(7200))
        return """
        {"readAt":"\(ago)","total":3,"on":2,"failing":1,"note":"Read from cron-job.org at 11:05 am",
         "jobs":[{"title":"Scorecard nightly backup","on":true,"result":"Failed: took too long","ok":false,"lastRun":"\(ago)","nextRun":"\(next)","seconds":30.0},
                 {"title":"Wire news","on":true,"result":"Passed","ok":true,"lastRun":"\(ago)","nextRun":"\(next)","seconds":0.5},
                 {"title":"Old job","on":false,"result":"Not run yet","ok":null,"lastRun":null,"nextRun":null,"seconds":null}]}
        """
    }

    /// The launcher's test list (1.1.9). "Test app" is an app every test machine has
    /// (Settings on the iPhone/iPad simulators, TextEdit on the Mac), so opening by
    /// app ID is really tried; the others are not installed, so the backup address is
    /// used, or the plain message when there is none.
    static let testAppID: String = {
        #if targetEnvironment(macCatalyst)
        return "com.apple.TextEdit"
        #else
        return "com.apple.Preferences"
        #endif
    }()
    static var launcher: String { """
    {"show":true,"apps":[
     {"name":"Test app","icon":"https://www.cuberoot-systems.com/console/launcher/ate.png","app":"\(testAppID)","open":""},
     {"name":"Scorecard","icon":"https://www.cuberoot-systems.com/console/launcher/scorecard.png","app":"io.github.willyros01.scorecard","open":"https://www.cuberoot-systems.com/scorecard/join/"},
     {"name":"Marker","icon":"https://www.cuberoot-systems.com/console/launcher/marker.png","app":"io.github.willyros01.marker","open":""},
     {"name":"Wire","icon":"https://www.cuberoot-systems.com/console/launcher/wire.png","open":"https://willyros01.github.io/balita/"}]}
    """ }

    static let cloudflare = """
    {"day":"2026-12-04","resetsAt":"2026-12-05T00:00:00.000Z","today":{"requests":2240,"errors":1,"neurons":1761,"scans":3},
     "limits":{"requests":100000,"neurons":10000},
     "helpers":[{"name":"The Marker","requests":1940,"errors":1,"cpuMs":4.7},{"name":"Wire","requests":300,"errors":0,"cpuMs":1.1}],
     "days":[{"day":"2026-12-04","requests":2240,"errors":1,"neurons":1761,"scans":3},{"day":"2026-12-03","requests":2200,"errors":0,"neurons":0,"scans":0},
             {"day":"2026-12-01","requests":0,"errors":0,"neurons":4699,"scans":8}],
     "month":{"requests":4440,"errors":1,"neurons":6460,"scans":11},
     "relay":{"from":"2026-11-04","today":"2026-12-04","days":[{"day":"2026-12-04","sent":400000000,"received":100000000,"bytes":500000000},
              {"day":"2026-11-20","sent":5000000000,"received":1000000000,"bytes":6000000000}],
              "bytes31":6500000000,"bytesMonth":500000000,"bytesToday":500000000,"freeBytes":1000000000000,"stopBytes":900000000000}}
    """

    static let cloudBusy = """
    {"project":"fidunio-fef13","asOf":"2026-12-03T21:30:00.000Z",
     "today":{"day":"2026-12-03","hours":2,"functions":[{"name":"helpalertsweepv1","runs":1440,"hours":2}],"db":{"reads":45000,"writes":100,"deletes":0}},
     "yesterday":{"day":"2026-12-02","hours":1.5,"functions":[{"name":"helpalertsweepv1","runs":1440,"hours":1.5}],"db":{"reads":100,"writes":10,"deletes":0}},
     "month":{"from":"2026-12-01","hours":4.5,"functions":[{"name":"helpalertsweepv1","runs":4320,"hours":4.5}]},
     "perDay":[{"day":"2026-12-01","hours":1},{"day":"2026-12-02","hours":1.5},{"day":"2026-12-03","hours":2,"soFar":true}],
     "free":{"hoursMonth":50,"db":{"reads":50000,"writes":20000,"deletes":20000}},
     "warnings":["Functions used 2.00 paid hours today so far (most: helpalertsweepv1)"]}
    """

    static let cloudQuiet = """
    {"project":"scorecard-f41b8","asOf":"2026-12-03T21:30:00.000Z",
     "today":{"day":"2026-12-03","hours":0,"functions":[],"db":{"reads":900,"writes":12,"deletes":1}},
     "yesterday":{"day":"2026-12-02","hours":0.25,"functions":[{"name":"sendLink","runs":3,"hours":0.25}],"db":{"reads":1200,"writes":30,"deletes":2}},
     "month":{"from":"2026-12-01","hours":0.5,"functions":[{"name":"sendLink","runs":6,"hours":0.5}]},
     "perDay":[{"day":"2026-12-01","hours":0.25},{"day":"2026-12-02","hours":0.25},{"day":"2026-12-03","hours":0,"soFar":true}],
     "free":{"hoursMonth":50,"db":{"reads":50000,"writes":20000,"deletes":20000}},
     "warnings":[]}
    """
}
#endif
