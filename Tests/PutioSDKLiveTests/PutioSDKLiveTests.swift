import XCTest

@testable import PutioSDK

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private struct AccountAndFiles {
  let sdk: PutioSDK

  func accountInfo() async throws {
    let account = try await sdk.getAccountInfo()

    XCTAssertFalse(account.username.isEmpty)
    XCTAssertGreaterThan(account.id, 0)
  }

  func validateToken() async throws {
    let validation = try await sdk.validateToken(token: sdk.config.token)

    XCTAssertTrue(validation.result)
    XCTAssertNotNil(validation.tokenID)
    XCTAssertNotNil(validation.tokenScope)
    XCTAssertNotNil(validation.userID)
  }

  func publicShares() async throws {
    let shares = try await sdk.listPublicShares()

    for share in shares {
      XCTAssertGreaterThan(share.id, 0)
      XCTAssertFalse(share.token.value.isEmpty)
      XCTAssertGreaterThan(share.userFile.id, 0)
    }
  }

  func filesAndTrash(requireTrash: Bool = false) async throws {
    let trashEnabled = try await sdk.getAccountSettings().trashEnabled
    let folderName = LiveSupport.uniqueName(prefix: "putio-swift-live")

    let created = try await sdk.createFolder(name: folderName, parentID: 0)
    let createdID = created.id
    XCTAssertGreaterThan(createdID, 0)

    do {
      let listing = try await sdk.getFiles(parentID: 0)
      XCTAssertTrue(listing.children.contains(where: { $0.id == createdID }))

      _ = try await sdk.deleteFiles(fileIDs: [createdID])

      if requireTrash {
        XCTAssertTrue(trashEnabled)
      } else {
        try XCTSkipIf(!trashEnabled, "Live test account has trash disabled")
      }

      let trash = try await sdk.listTrash()
      XCTAssertTrue(trash.files.contains(where: { $0.id == createdID }))

      _ = try await sdk.restoreTrashFiles(fileIDs: [createdID], cursor: nil)

      let restored = try await waitForFileReachable(fileID: createdID)
      XCTAssertEqual(restored.id, createdID)
    } catch {
      await cleanup(fileID: createdID)
      throw error
    }

    await cleanup(fileID: createdID)
  }

  func listThroughCursor() async throws {
    let folderName = LiveSupport.uniqueName(prefix: "putio-swift-live-cursor")
    let created = try await sdk.createFolder(name: folderName, parentID: 0)
    let parentID = created.id
    XCTAssertGreaterThan(parentID, 0)

    do {
      var expectedIDs: Set<Int> = []
      for index in 0..<3 {
        let child = try await sdk.createFolder(name: "page-\(index)", parentID: parentID)
        expectedIDs.insert(child.id)
      }

      let firstPage = try await sdk.getFiles(
        parentID: parentID, query: PutioFilesListQuery(perPage: 2, total: true))
      XCTAssertEqual(firstPage.children.count, 2)
      XCTAssertEqual(firstPage.total, 3)
      let cursor = try XCTUnwrap(
        firstPage.cursor, "backend should return a cursor for a partial page")

      let secondPage = try await sdk.continueFiles(
        cursor: cursor, query: PutioFilesListContinueQuery(perPage: 2))
      XCTAssertEqual(secondPage.children.count, 1)
      XCTAssertNil(secondPage.cursor)

      let ids = (firstPage.children + secondPage.children).map(\.id)
      XCTAssertEqual(Set(ids).count, ids.count)
      XCTAssertEqual(Set(ids), expectedIDs)
    } catch {
      await cleanup(fileID: parentID)
      throw error
    }

    await cleanup(fileID: parentID)
  }

  private func cleanup(fileID: Int) async {
    _ = try? await sdk.deleteFiles(fileIDs: [fileID])
    _ = try? await sdk.deleteTrashFiles(fileIDs: [fileID], cursor: nil)
  }

  private func waitForFileReachable(fileID: Int) async throws -> PutioFile {
    var lastError: Error?
    for _ in 0..<10 {
      do {
        return try await sdk.getFile(fileID: fileID)
      } catch {
        lastError = error
        try await Task.sleep(nanoseconds: 500_000_000)
      }
    }

    throw lastError ?? URLError(.resourceUnavailable)
  }
}

/// Fails every request that would leave putilator, also one that follows a redirect.
private final class OtherOrigins: URLProtocol {
  private static let port = ProcessInfo.processInfo.environment["PUTILATOR_PORT"].flatMap(Int.init)

  override class func canInit(with request: URLRequest) -> Bool {
    request.url?.scheme != "http" || request.url?.host != "127.0.0.1" || request.url?.port != port
  }

  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    let origin = "\(request.url?.host ?? "unknown"):\(request.url?.port ?? 0)"
    let error = URLError(
      .unsupportedURL,
      userInfo: [NSLocalizedDescriptionKey: "Blocked a request outside putilator, to \(origin)"])
    client?.urlProtocol(self, didFailWithError: error)
  }

  override func stopLoading() {}
}

final class PutilatorTests: XCTestCase {
  func testAccountAndFiles() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let value = env["PUTILATOR_PORT"] else { throw XCTSkip("Run make putilator-test") }
    let port = try XCTUnwrap(UInt16(value))
    let token = try XCTUnwrap(env["PUTILATOR_TOKEN"])
    let config = PutioSDKConfig(
      baseURL: "http://127.0.0.1:\(port)/v2", clientID: "offline", token: token)
    let session = URLSessionConfiguration.ephemeral
    session.protocolClasses = [OtherOrigins.self] + (session.protocolClasses ?? [])
    let sdk = PutioSDK(config: config, urlSession: URLSession(configuration: session))
    let checks = AccountAndFiles(sdk: sdk)
    try await checks.accountInfo()
    try await checks.validateToken()
    try await checks.filesAndTrash(requireTrash: true)
    try await checks.listThroughCursor()

    let search = try await sdk.searchFiles(query: PutioFileSearchQuery(keyword: "Northbound"))
    XCTAssertEqual(
      search.files.map(\.name).sorted(), ["Northbound (2019).en.srt", "Northbound (2019).mp4"])

    let video = try XCTUnwrap(search.files.first { $0.name == "Northbound (2019).mp4" })
    XCTAssertGreaterThan(video.id, 0)
    let share = try await sdk.createPublicShare(fileID: video.id)
    XCTAssertGreaterThan(share.id, 0)
    let shares = try await sdk.listPublicShares()
    let listed = try XCTUnwrap(shares.first { $0.id == share.id }, "Missing share \(share.id)")
    XCTAssertEqual(listed.userFile.id, video.id)
    XCTAssertFalse(listed.token.value.isEmpty)

    _ = try await sdk.deletePublicShare(id: share.id)
    let remaining = try await sdk.listPublicShares()
    XCTAssertFalse(remaining.contains { $0.id == share.id })

    do {
      _ = try await sdk.continueFiles(cursor: "invalid")
      XCTFail("An invalid cursor returned a page")
    } catch let error as PutioSDKError {
      XCTAssertEqual(error.statusCode, 400)
      XCTAssertEqual(error.apiErrorType, "BadRequest")
    }
  }
}

final class PutioSDKLiveTests: XCTestCase {
  func testAccountInfoLoadsAgainstRealAPI() async throws {
    try await AccountAndFiles(sdk: LiveSupport.newAuthedClient()).accountInfo()
  }

  func testValidateTokenLoadsAgainstRealAPI() async throws {
    try await AccountAndFiles(sdk: LiveSupport.newAuthedClient()).validateToken()
  }

  func testPublicSharesListAgainstRealAPI() async throws {
    try await AccountAndFiles(sdk: LiveSupport.newAuthedClient()).publicShares()
  }

  func testFilesAndTrashDisposableFlow() async throws {
    try await AccountAndFiles(sdk: LiveSupport.newAuthedClient()).filesAndTrash()
  }

  func testFilesListingContinuesThroughCursorAgainstRealAPI() async throws {
    try await AccountAndFiles(sdk: LiveSupport.newAuthedClient()).listThroughCursor()
  }

  func testTransfersReadPathsLoadAgainstRealAPI() async throws {
    let sdk = try LiveSupport.newAuthedClient()
    let listed = try await sdk.listTransfers(query: PutioTransfersListQuery(perPage: 5))
    let count = try await sdk.countTransfers()
    let probeURL = "https://example.invalid/swift-live-transfer.iso"
    let info = try await sdk.getTransferInfo(urls: [probeURL])

    XCTAssertLessThanOrEqual(listed.transfers.count, 5)
    XCTAssertGreaterThanOrEqual(count, 0)
    XCTAssertGreaterThanOrEqual(info.diskAvailable, 0)
    XCTAssertEqual(info.items.count, 1)
    XCTAssertEqual(info.items.first?.url, probeURL)

    if let cursor = listed.cursor, !cursor.isEmpty {
      let continued = try await sdk.continueTransfers(
        cursor: cursor,
        query: PutioTransfersListQuery(perPage: 5)
      )
      XCTAssertLessThanOrEqual(continued.transfers.count, 5)
    }

    if let transfer = listed.transfers.first {
      let fetched = try await sdk.getTransfer(id: transfer.id)
      XCTAssertEqual(fetched.id, transfer.id)
      XCTAssertFalse(fetched.name.isEmpty)
    }
  }

  func testPlaybackHelpersLoadAndRestoreAgainstRealAPI() async throws {
    let sdk = try LiveSupport.newAuthedClient()
    let video = try await findOwnedVideoCandidate(sdk: sdk)
    try XCTSkipIf(video == nil, "No owned video candidate found for playback live coverage")
    let candidate = try XCTUnwrap(video)

    let subtitles = try await sdk.getSubtitles(fileID: candidate.id)
    if let subtitle = subtitles.subtitles.first {
      XCTAssertFalse(subtitle.key.isEmpty)
      XCTAssertFalse(subtitle.languageCode.isEmpty)
      XCTAssertFalse(subtitle.url.isEmpty)
    }

    let before = try await sdk.getStartFrom(fileID: candidate.id)
    let probe = before == 37 ? 0 : 37

    do {
      _ = try await sdk.setStartFrom(fileID: candidate.id, time: probe)
      let updated = try await sdk.getStartFrom(fileID: candidate.id)
      XCTAssertEqual(updated, probe)

      _ = try await sdk.resetStartFrom(fileID: candidate.id)
      let reset = try await sdk.getStartFrom(fileID: candidate.id)
      XCTAssertEqual(reset, 0)
    } catch {
      try await restoreStartFrom(sdk: sdk, fileID: candidate.id, original: before)
      throw error
    }

    try await restoreStartFrom(sdk: sdk, fileID: candidate.id, original: before)
  }

  func testVideoPlaybackSourceResolvesAgainstRealAPI() async throws {
    let sdk = try LiveSupport.newAuthedClient()
    let search = try await sdk.searchFiles(
      query: PutioFileSearchQuery(keyword: "mp4", perPage: 10)
    )
    let candidates = search.files.filter { $0.type == .video && !$0.isShared }
    let downloadToken = try await LiveSupport.downloadToken(sdk: sdk)

    for candidate in candidates {
      let resolution = try await sdk.resolveVideoPlaybackSource(
        fileID: candidate.id, downloadToken: downloadToken)
      guard case .ready(let source) = resolution else {
        continue
      }

      let components = try XCTUnwrap(
        URLComponents(url: source.url, resolvingAgainstBaseURL: false))
      let queryItems = components.queryItems ?? []
      let expectedStartFrom = try await sdk.getStartFrom(fileID: candidate.id)

      XCTAssertTrue(
        components.path.hasSuffix("/files/\(candidate.id)/hls/media.m3u8")
      )
      XCTAssertEqual(
        queryItems.first(where: { $0.name == "subtitle_key" })?.value,
        "all"
      )
      XCTAssertEqual(queryItems.first(where: { $0.name == "oauth_token" })?.value, downloadToken)
      XCTAssertEqual(source.startFrom, expectedStartFrom)
      try await assertHLSPlaylistLoads(from: source.url)
      return
    }

    throw XCTSkip("No already-playable owned video candidate found for playback resolution")
  }

  func testAudioPlaybackSourceResolvesAgainstRealAPI() async throws {
    let sdk = try LiveSupport.newAuthedClient()
    let search = try await sdk.searchFiles(
      query: PutioFileSearchQuery(keyword: "mp3", perPage: 10)
    )
    let candidates = search.files.filter { $0.type == .audio && !$0.isShared }
    let downloadToken = try await LiveSupport.downloadToken(sdk: sdk)

    for candidate in candidates {
      let source = try await sdk.resolveAudioPlaybackSource(
        fileID: candidate.id, downloadToken: downloadToken)
      let components = try XCTUnwrap(
        URLComponents(url: source.url, resolvingAgainstBaseURL: false))
      let queryItems = components.queryItems ?? []
      let expectedStartFrom = try await sdk.getStartFrom(fileID: candidate.id)

      XCTAssertTrue(components.path.hasSuffix("/files/\(candidate.id)/stream"))
      XCTAssertEqual(queryItems.first(where: { $0.name == "oauth_token" })?.value, downloadToken)
      XCTAssertEqual(source.startFrom, expectedStartFrom)
      return
    }

    throw XCTSkip("No owned audio candidate found for playback resolution")
  }

  func testAudioPlaybackSourceRejectsVideoAgainstRealAPI() async throws {
    let sdk = try LiveSupport.newAuthedClient()
    let search = try await sdk.searchFiles(
      query: PutioFileSearchQuery(keyword: "mp4", perPage: 10)
    )
    let candidate = try XCTUnwrap(
      search.files.first { $0.type == .video && !$0.isShared },
      "No owned video candidate found for audio playback rejection"
    )
    let downloadToken = try await LiveSupport.downloadToken(sdk: sdk)

    do {
      _ = try await sdk.resolveAudioPlaybackSource(
        fileID: candidate.id, downloadToken: downloadToken)
      XCTFail("Expected a video file to be rejected")
    } catch let error as PutioAudioPlaybackResolutionError {
      XCTAssertEqual(error, .unsupportedFileType(.video))
    }
  }

  private func assertHLSPlaylistLoads(from url: URL) async throws {
    var request = URLRequest(url: url)
    request.setValue("bytes=0-4095", forHTTPHeaderField: "Range")
    request.timeoutInterval = 15

    let session = URLSession(configuration: .ephemeral)
    defer { session.finishTasksAndInvalidate() }

    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: request)
    } catch let error as URLError {
      XCTFail("HLS playlist request failed with URL error \(error.code.rawValue)")
      return
    } catch {
      XCTFail("HLS playlist request failed with \(type(of: error))")
      return
    }

    guard let httpResponse = response as? HTTPURLResponse else {
      return XCTFail("HLS playlist request did not return an HTTP response")
    }
    XCTAssertTrue(
      [200, 206].contains(httpResponse.statusCode),
      "HLS playlist returned HTTP \(httpResponse.statusCode)"
    )
    XCTAssertTrue(
      String(decoding: data.prefix(4096), as: UTF8.self).contains("#EXTM3U"),
      "HLS response did not contain a playlist header"
    )
  }

  private func findOwnedVideoCandidate(sdk: PutioSDK) async throws -> PutioFile? {
    let search = try await sdk.searchFiles(
      query: PutioFileSearchQuery(keyword: "mp4", perPage: 10)
    )
    return search.files.first { file in
      file.type == .video && !file.isShared
    }
  }

  private func restoreStartFrom(sdk: PutioSDK, fileID: Int, original: Int) async throws {
    if original == 0 {
      _ = try await sdk.resetStartFrom(fileID: fileID)
    } else {
      _ = try await sdk.setStartFrom(fileID: fileID, time: original)
    }
  }
}
