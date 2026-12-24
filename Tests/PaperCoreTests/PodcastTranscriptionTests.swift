import Foundation
@_spi(Testing) import PaperCore

private final class PodcastUploadProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var requests: [(URLRequest, Data)] = []
    static var calls: [(URLRequest, Data)] { lock.withLock { requests } }
    static func reset() { lock.withLock { requests.removeAll() } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 1024)
            while true {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                data.append(contentsOf: buffer.prefix(count))
            }
        }
        Self.lock.withLock { Self.requests.append((request, data)) }
        let body = String(decoding: data, as: UTF8.self)
        var status = 200
        var reply = #"{"text":"  An English transcript.\n"}"#
        if body.contains("quota-test") {
            status = 429
            reply = #"{"error":{"code":"insufficient_quota","message":"private-episode"}}"#
        } else if body.contains("bad-response") {
            reply = #"{"detail":"private-episode"}"#
        } else if body.contains("silence-test") {
            reply = #"{"text":"  "}"#
        } else if body.contains("cancel-test") {
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil,
                                       headerFields: ["Content-Type":"application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

func runPodcastTranscriptionChecks() async throws {
    PodcastUploadProtocol.reset()
    defer { PodcastUploadProtocol.reset() }
    let client = OpenAIClient(apiKey: "fixture-only", protocolClass: PodcastUploadProtocol.self)
    let bytes = Data([0, 13, 10, 255, 17, 17, 222])
    let transcript = try await client.transcribePodcast(audio: bytes, filename: "/private/private-episode.M4A",
                                                        prompt: "  Example Show  ")
    XCTAssertEqual(transcript, "An English transcript.")
    guard let (request, data) = PodcastUploadProtocol.calls.first,
          let header = request.value(forHTTPHeaderField: "Content-Type") else {
        fail("Missing podcast upload")
        return
    }
    XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/audio/transcriptions")
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer fixture-only")
    let prefix = "multipart/form-data; boundary="
    XCTAssertTrue(header.hasPrefix(prefix))
    let boundary = String(header.dropFirst(prefix.count))
    let body = String(decoding: data, as: UTF8.self)
    XCTAssertTrue(body.hasPrefix("--\(boundary)\r\n"))
    XCTAssertTrue(body.contains("name=\"model\"\r\n\r\ngpt-transcribe\r\n"))
    XCTAssertTrue(body.contains("name=\"response_format\"\r\n\r\njson\r\n"))
    XCTAssertTrue(body.contains("name=\"prompt\"\r\n\r\nExample Show\r\n"))
    XCTAssertTrue(!body.contains("private-episode") && !body.contains("fixture-only"))
    var file = Data("name=\"file\"; filename=\"podcast.m4a\"\r\nContent-Type: audio/mp4\r\n\r\n".utf8)
    file.append(bytes)
    file.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
    XCTAssertEqual(Data(data.suffix(file.count)), file)

    _ = try await client.transcribePodcast(audio: bytes, filename: "clip.mp3")
    let mp3 = String(decoding: PodcastUploadProtocol.calls.last!.1, as: UTF8.self)
    XCTAssertTrue(mp3.contains("podcast.mp3") && mp3.contains("audio/mpeg"))
    XCTAssertTrue(!mp3.contains("name=\"prompt\""))
    for (source, name) in [(Data(), "empty.mp3"), (bytes, "clip.mp4"), (Data(count: 25_000_001), "large.m4a")] {
        do {
            _ = try await client.transcribePodcast(audio: source, filename: name)
            fail("Invalid podcast upload passed validation")
        } catch {}
    }
    XCTAssertEqual(PodcastUploadProtocol.calls.count, 2)
    let silent = try await client.transcribePodcast(audio: bytes, filename: "part.m4a", prompt: "silence-test")
    XCTAssertTrue(silent.isEmpty)
    for hint in ["quota-test", "bad-response"] {
        do {
            _ = try await client.transcribePodcast(audio: bytes, filename: "part.m4a", prompt: hint)
            fail("Invalid podcast response accepted")
        } catch {
            XCTAssertTrue(!error.localizedDescription.contains("private-episode"))
            if hint == "quota-test" { XCTAssertTrue(error.localizedDescription.contains("额度不足")) }
        }
    }
    let task = Task { try await client.transcribePodcast(audio: bytes, filename: "clip.m4a", prompt: "cancel-test") }
    for _ in 0..<100 where PodcastUploadProtocol.calls.count < 6 { try await Task.sleep(for: .milliseconds(10)) }
    XCTAssertEqual(PodcastUploadProtocol.calls.count, 6)
    task.cancel()
    do { _ = try await task.value; fail("Cancelled transcription completed") }
    catch is CancellationError {}
}
