import Foundation
import InsomnimacCore
import Network
import Testing

extension PowerAssertionTests {
    @Suite struct TailnetListenerTests {
        @Test func aHoldFromTheTailnetIsTakenAndRepliesWithWhenItEnds() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let address = try #require(TailnetListener.tailscaleAddress())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { address })
            listener.start()
            let port = try await boundPort(of: listener)

            let (body, response) = try await send("POST", "http://\(address):\(port)/hold")

            #expect(response.statusCode == 200)
            #expect(response.value(forHTTPHeaderField: "Content-Type") == "text/plain; charset=utf-8")
            #expect(response.value(forHTTPHeaderField: "Connection") == "close")
            #expect(body.wholeMatch(of: /Held until \d\d:\d\d/) != nil)
            #expect(assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aHoldEndingOnTheNextDaySaysTomorrow() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let address = try #require(TailnetListener.tailscaleAddress())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 86_400), port: 0, bindAddress: { address })
            listener.start()
            let port = try await boundPort(of: listener)

            let (body, _) = try await send("POST", "http://\(address):\(port)/hold")

            #expect(body.wholeMatch(of: /Held until \d\d:\d\d tomorrow/) != nil)
        }

        @Test func anotherMethodOrPathIsTurnedAwayWithoutAHold() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let address = try #require(TailnetListener.tailscaleAddress())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { address })
            listener.start()
            let port = try await boundPort(of: listener)

            let (_, wrongMethod) = try await send("GET", "http://\(address):\(port)/hold")
            let (_, wrongPath) = try await send("POST", "http://\(address):\(port)/elsewhere")

            #expect(wrongMethod.statusCode == 405)
            #expect(wrongPath.statusCode == 404)
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aPeerOutsideTheTailnetIsClosedWithoutAReply() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let loopback = try #require(IPv4Address("127.0.0.1"))
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { loopback })
            listener.start()
            let port = try await boundPort(of: listener)

            await #expect(throws: URLError.self) {
                try await send("POST", "http://127.0.0.1:\(port)/hold")
            }
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }
    }
}

private func boundPort(of listener: TailnetListener) async throws -> UInt16 {
    for _ in 0..<50 {
        if let port = listener.boundPort {
            return port
        }
        try await Task.sleep(for: .milliseconds(20))
    }
    throw ListenerNeverBound()
}

private struct ListenerNeverBound: Error {}

private func send(_ method: String, _ url: String) async throws -> (String, HTTPURLResponse) {
    var request = URLRequest(url: URL(string: url)!)
    request.httpMethod = method
    request.timeoutInterval = 5
    let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
    return (String(decoding: data, as: UTF8.self), response as! HTTPURLResponse)
}
