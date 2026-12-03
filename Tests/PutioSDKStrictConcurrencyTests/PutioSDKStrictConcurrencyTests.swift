import PutioSDK
import XCTest

final class PutioSDKStrictConcurrencyTests: XCTestCase {
  func testClientCanBeOwnedByAnActor() async {
    let owner = SDKOwner()
    let token = await owner.updateToken()

    XCTAssertEqual(token, "actor-token")
  }

  @available(*, deprecated)
  func testDeprecatedConfigTypesStaySendableUntilRemoval() {
    requireSendable(PutioConfig.self)
    requireSendable(PutioConfigUpdate.self)
  }

  func testLowRiskValueTypesAreSendable() {
    requireSendable(PutioSDKConfig.self)
    requireSendable(PutioConfigInputError.self)
    requireSendable(PutioSearchHistoryConfig.self)
    requireSendable(PutioChromecastPlaybackType.self)
    requireSendable(PutioFileType.self)
    requireSendable(PutioTransferType.self)
    requireSendable(PutioTransferStatus.self)
    requireSendable(PutioVideoPlaybackSource.self)
    requireSendable(PutioVideoPlaybackResolution.self)
    requireSendable(PutioVideoPlaybackResolutionError.self)
    requireSendable(PutioAudioPlaybackSource.self)
    requireSendable(PutioAudioPlaybackResolutionError.self)
    requireSendable(PutioStreamingMethod.self)
    requireSendable(PutioPlaybackReason.self)
    requireSendable(PutioOriginalVideoSupport.self)
    requireSendable(PutioPlaybackStreamKind.self)
    requireSendable(PutioPlaybackStream.self)
    requireSendable(PutioPlaybackPlan.self)
    requireSendable(PutioPlaybackPlanError.self)
    requireSendable(PutioPlaybackState.self)
    requireSendable(PutioMediaInfo.self)
    requireSendable(PutioMediaFormat.self)
    requireSendable(PutioMediaStream.self)
    requireSendable(PutioMediaStreamType.self)
    requireSendable(PutioPlaybackIssue.self)
    requireSendable(PutioMp4ConversionStatus.self)
    requireSendable(PutioAccountStatus.self)
    requireSendable(PutioAccountInfoQuery.self)
    requireSendable(PutioAccountSettingsPatch.self)
    requireSendable(PutioTwoFactorSettings.self)
    requireSendable(PutioAccountSettingsUpdate.self)
    requireSendable(PutioAccountClearOptions.self)
    requireSendable(PutioOAuthCallbackError.self)
    requireSendable(PutioOAuthStateError.self)
    requireSendable(PutioDeviceCodeAuthorization.self)
    requireSendable(PutioOAuthClient.self)
    requireSendable(PutioFileSearchQuery.self)
    requireSendable(PutioFileSearchContinueQuery.self)
    requireSendable(PutioFilesMoveError.self)
    requireSendable(PutioFilesMoveResponse.self)
    requireSendable(PutioVideoMetadata.self)
    requireSendable(PutioNextFileType.self)
    requireSendable(PutioFilesListQuery.self)
    requireSendable(PutioFilesListContinueQuery.self)
    requireSendable(PutioFileDetailsQuery.self)
    requireSendable(PutioFileDeleteOptions.self)
    requireSendable(PutioHistoryEventsQuery.self)
    requireSendable(PutioSDKRequestConfig.self)
    requireSendable(PutioSDKErrorType.self)
    requireSendable(PutioSDKErrorRequestInformation.self)
    requireSendable(PutioSDKError.self)
    requireSendable(PutioOKResponse.self)
    requireSendable(PutioSharedFileCloneInfo.self)
    requireSendable(PutioSharedFileCloneLimit.self)
    requireSendable(PutioSharedFileCloneStatus.self)
    requireSendable(PutioTransferLink.self)
    requireSendable(PutioTransfer.self)
    requireSendable(PutioTransfersListQuery.self)
    requireSendable(PutioTransfersListResponse.self)
    requireSendable(PutioTransferAddInput.self)
    requireSendable(PutioTransferInfoItem.self)
    requireSendable(PutioTransferInfoResponse.self)
    requireSendable(PutioTransfersAddManyError.self)
    requireSendable(PutioTransfersAddManyResponse.self)
    requireSendable(PutioTransfersCleanResponse.self)
    requireSendable(PutioTrashListQuery.self)
    requireSendable(PutioPublicShareToken.self)
    requireSendable(PutioPublicShareOwner.self)
    requireSendable(PutioPublicShareFile.self)
    requireSendable(PutioPublicShare.self)
    requireSendable(PutioPublicShareRefusal.self)
  }

  // Anchors `auditAsyncConsumerSurface` so dead-code cleanup can't silently drop the
  // compile-only Swift 6 audit; nothing here executes the closure, it only has to exist.
  @MainActor
  func testAuditAsyncConsumerSurfaceStaysReachable() {
    let audit: (PutioSDK) async throws -> Void = auditAsyncConsumerSurface
    XCTAssertNotNil(audit)
  }
}

private func requireSendable<T: Sendable>(_: T.Type) {}

private actor SDKOwner {
  private let sdk = PutioSDK(config: PutioSDKConfig(clientID: "strict-consumer"))

  func updateToken() -> String {
    sdk.setToken(token: "actor-token")
    return sdk.config.token
  }
}

// This function is intentionally compile-only. It verifies that a Swift 6 app can
// keep legacy mutable response models on its actor while using every SDK domain.
@MainActor
private func auditAsyncConsumerSurface(_ sdk: PutioSDK) async throws {
  _ = try await sdk.getAccountInfo()
  _ = try await sdk.getAccountSettings()
  _ = try await sdk.getAuthCode()
  _ = try await sdk.awaitDeviceCodeAuthorization(code: "code")
  _ = try await sdk.validateToken(token: "token")
  _ = try await sdk.logout()
  _ = try await sdk.logout(token: "token")
  _ = try await sdk.getRecoveryCodes()
  _ = try await sdk.getConfig(as: [String: Bool].self)
  _ = try await sdk.getConfigValue(key: "key", as: Bool.self)
  _ = try await sdk.setConfigValue(key: "key", true)
  _ = try await sdk.writeConfig(["key": true])
  _ = try await sdk.deleteConfigValue(key: "key")
  _ = try await sdk.getSearchHistoryConfig()
  _ = try await sdk.setSearchHistory(["query"])
  _ = try await sdk.setSearchHistoryEnabled(true)
  _ = try await sdk.clearSearchHistory()
  _ = try await sdk.searchFiles(query: PutioFileSearchQuery(keyword: "query"))
  _ = try await sdk.getFiles(parentID: 0)
  _ = try await sdk.continueFiles(cursor: "cursor")
  _ = try await sdk.getFile(fileID: 1)
  _ = try await sdk.findNextFile(fileID: 1, fileType: .video)
  _ = try await sdk.findNextFileIfAvailable(fileID: 1, fileType: .video)
  _ = try await sdk.resolveVideoPlaybackSource(fileID: 1, downloadToken: "download-token")
  _ = try await sdk.resolvePlayback(
    fileID: 1, downloadToken: "download-token", method: .directPlay
  ) { _ in .playable }
  _ = try await sdk.resolveAudioPlaybackSource(fileID: 1, downloadToken: "download-token")
  _ = try await sdk.getMp4ConversionStatus(fileID: 1)
  _ = try await sdk.deleteMp4(fileID: 1)
  _ = try await sdk.getGrants()
  _ = try await sdk.getClients()
  _ = try await sdk.getAppIcon(appID: 1)
  _ = try await sdk.getHistoryEvents()
  _ = try await sdk.listPublicShares()
  _ = try await sdk.createPublicShare(fileID: 1)
  _ = try await sdk.deletePublicShare(id: 1)
  let ingredients = PutioIFTTTPlaybackEventIngredients(
    fileId: 1,
    fileName: "Movie",
    fileType: "VIDEO"
  )
  let event = PutioIFTTTPlaybackEvent(
    eventType: "playback_started",
    ingredients: ingredients
  )
  _ = try await sdk.sendIFTTTEvent(event: event)
  // Mutating after the `await` proves `ingredients` is still actor-owned, not sent away.
  ingredients.fileName = "Movie 2"
  _ = try await sdk.getRoutes()
  _ = try await sdk.getSubtitles(fileID: 1)
  _ = try await sdk.listTransfers()
  _ = try await sdk.getTransfer(id: 1)
  _ = try await sdk.getTransferInfo(urls: ["https://example.com/file"])
  _ = try await sdk.listTrash()
}
