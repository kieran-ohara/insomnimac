import Foundation
import InsomnimacCore
import Network
import Synchronization
import Testing

extension PowerAssertionTests {
    @Suite struct TailnetListenerTests {
        @Test func aHoldFromTheTailnetIsTakenAndRepliesWithWhenItEnds() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)

            let (body, response) = try await send("POST", "http://\(tailnet.ipv4):\(port)/hold")

            #expect(response.statusCode == 200)
            #expect(response.value(forHTTPHeaderField: "Content-Type") == "text/plain; charset=utf-8")
            #expect(response.value(forHTTPHeaderField: "Connection") == "close")
            // A minute before local midnight the hold ends tomorrow.
            #expect(body.wholeMatch(of: /Held until \d\d:\d\d( tomorrow)?/) != nil)
            #expect(assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aHoldEndingOnTheNextDaySaysTomorrow() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            // 25 hours reaches the next date even on a day the clocks go back.
            let listener = TailnetListener(sleepHold: SleepHold(limit: 90_000), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)

            let (body, _) = try await send("POST", "http://\(tailnet.ipv4):\(port)/hold")

            #expect(body.wholeMatch(of: /Held until \d\d:\d\d tomorrow/) != nil)
        }

        @Test func anotherMethodOrPathIsTurnedAwayWithoutAHold() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)

            let (_, wrongMethod) = try await send("GET", "http://\(tailnet.ipv4):\(port)/hold")
            let (_, wrongPath) = try await send("POST", "http://\(tailnet.ipv4):\(port)/elsewhere")

            #expect(wrongMethod.statusCode == 405)
            #expect(wrongPath.statusCode == 404)
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aReleaseAfterAHoldSaysReleased() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)
            _ = try await send("POST", "http://\(tailnet.ipv4):\(port)/hold")

            let (body, response) = try await send("POST", "http://\(tailnet.ipv4):\(port)/release")

            #expect(response.statusCode == 200)
            #expect(body == "Released")
        }

        @Test func aReleaseWithNoHoldSaysNoHold() async throws {
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)

            let (body, response) = try await send("POST", "http://\(tailnet.ipv4):\(port)/release")

            #expect(response.statusCode == 200)
            #expect(body == "No hold")
        }

        @Test func aReleaseByAnotherMethodIsTurnedAwayAndKeepsTheHold() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)
            _ = try await send("POST", "http://\(tailnet.ipv4):\(port)/hold")

            let (_, response) = try await send("GET", "http://\(tailnet.ipv4):\(port)/release")

            #expect(response.statusCode == 405)
            #expect(assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aRequestThatIsNotHTTP1_1IsClosedWithoutAReply() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)
            let client = try RawClient(tailnet.ipv4, port)

            try client.send("POST /hold HTTP/9\r\n\r\n")

            #expect(client.reply() == "")
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test(arguments: [
            "POST  /hold HTTP/1.1\r\n\r\n",
            "POST /hold HTTP/1.1\r\nNo colon here\r\n\r\n",
        ])
        func aMalformedRequestIsClosedWithoutAReply(request: String) async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)
            let client = try RawClient(tailnet.ipv4, port)

            try client.send(request)

            #expect(client.reply() == "")
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aListenerNoLongerReferencedStopsListening() async throws {
            let tailnet = try #require(TailnetAddress.current())
            var listener: TailnetListener? = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener?.start()
            let port = try await boundPort(of: try #require(listener))

            listener = nil
            try await Task.sleep(for: .milliseconds(200))

            #expect(throws: RawClient.Failed.self) {
                try RawClient(tailnet.ipv4, port)
            }
        }

        @Test func headersLongerThan8KBAreClosedWithoutAReply() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)
            let client = try RawClient(tailnet.ipv4, port)

            try client.send("POST /hold HTTP/1.1\r\nX-Padding: " + String(repeating: "a", count: 8000))
            try await Task.sleep(for: .milliseconds(200))
            try client.send(String(repeating: "a", count: 1000) + "\r\n\r\n")

            #expect(client.reply() == "")
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aPeerOutsideTheTailnetIsClosedWithoutAReply() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let loopback = TailnetAddress(ipv4: try #require(IPv4Address("127.0.0.1")), interface: "lo0")
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { loopback })
            listener.start()
            let port = try await boundPort(of: listener)

            await #expect(throws: URLError.self) {
                try await send("POST", "http://127.0.0.1:\(port)/hold")
            }
            #expect(!assertionsHeldByThisProcess().contains { $0.type == "PreventUserIdleSystemSleep" })
        }

        @Test func aClientThatHangsUpBeforeTheReplyLeavesTheListenerServing() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: { tailnet })
            listener.start()
            let port = try await boundPort(of: listener)

            // Enough hang-ups that some land between the request being read
            // and the reply being written.
            for _ in 0..<200 {
                let client = try RawClient(tailnet.ipv4, port)
                try client.send("POST /hold HTTP/1.1\r\n\r\n")
                client.reset()
            }
            let (_, response) = try await send("POST", "http://\(tailnet.ipv4):\(port)/hold")

            #expect(response.statusCode == 200)
        }

        @Test func theListenerMovesWhenTheTailscaleAddressAppearsOrChanges() async throws {
            releaseEveryAssertionHeldByThisProcess()
            defer { releaseEveryAssertionHeldByThisProcess() }
            let tailnet = try #require(TailnetAddress.current())
            let loopback = TailnetAddress(ipv4: try #require(IPv4Address("127.0.0.1")), interface: "lo0")
            let current = Mutex<(address: TailnetAddress?, lookups: Int)>((nil, 0))
            let listener = TailnetListener(sleepHold: SleepHold(limit: 60), port: 0, bindAddress: {
                current.withLock {
                    $0.lookups += 1
                    return $0.address
                }
            })
            listener.start()
            try await waitUntil { current.withLock { $0.lookups } >= 1 }
            #expect(listener.boundPort == nil)

            current.withLock { $0.address = loopback }
            try await waitUntil(within: .seconds(7)) { listener.boundPort != nil }
            current.withLock { $0.address = tailnet }
            let served = try await waitUntil(within: .seconds(7)) {
                guard let port = listener.boundPort else {
                    return false
                }
                return (try? await send("POST", "http://\(tailnet.ipv4):\(port)/hold"))?.1.statusCode == 200
            }

            #expect(served)
        }
    }
}

private func boundPort(of listener: TailnetListener) async throws -> UInt16 {
    try await waitUntil { listener.boundPort != nil }
    return try #require(listener.boundPort)
}

@discardableResult
private func waitUntil(
    within limit: Duration = .seconds(1),
    _ condition: () async -> Bool
) async throws -> Bool {
    let deadline = ContinuousClock.now + limit
    while ContinuousClock.now < deadline {
        if await condition() {
            return true
        }
        try await Task.sleep(for: .milliseconds(20))
    }
    throw TimedOut()
}

private struct TimedOut: Error {}

private func send(_ method: String, _ url: String) async throws -> (String, HTTPURLResponse) {
    var request = URLRequest(url: URL(string: url)!)
    request.httpMethod = method
    request.timeoutInterval = 5
    let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
    return (String(decoding: data, as: UTF8.self), response as! HTTPURLResponse)
}
