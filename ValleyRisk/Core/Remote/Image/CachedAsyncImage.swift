//
//  CachedAsyncImage.swift
//  ValleyRisk
//

import CryptoKit
import SwiftUI
import UIKit

/// 원격 이미지 원본 데이터를 메모리와 caches 디렉터리에 보관합니다.
/// 같은 URL을 여러 화면에서 동시에 요청하면 진행 중인 다운로드 하나를 공유합니다.
actor RemoteImageDataCache {
    static let shared = RemoteImageDataCache()

    private static let diskLifetime: TimeInterval = 7 * 24 * 60 * 60
    private static let maximumImageByteCount = 15 * 1_024 * 1_024

    private let memoryCache = NSCache<NSURL, NSData>()
    private let directoryURL: URL
    private var inFlightTasks: [URL: Task<Data, Error>] = [:]

    private init() {
        memoryCache.countLimit = 200
        memoryCache.totalCostLimit = 64 * 1_024 * 1_024

        let fileManager = FileManager.default
        let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        directoryURL = cachesURL.appendingPathComponent(
            "RemoteImages",
            isDirectory: true
        )
        try? fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    func data(for url: URL) async throws -> Data {
        if let cachedData = memoryCache.object(forKey: url as NSURL) {
            return cachedData as Data
        }

        let fileURL = diskFileURL(for: url)
        if let diskData = validDiskData(at: fileURL) {
            storeInMemory(diskData, for: url)
            return diskData
        }

        if let inFlightTask = inFlightTasks[url] {
            return try await inFlightTask.value
        }

        let task = Task<Data, Error> {
            try await Self.downloadData(from: url)
        }
        inFlightTasks[url] = task

        do {
            let downloadedData = try await task.value
            inFlightTasks[url] = nil
            storeInMemory(downloadedData, for: url)
            storeOnDisk(downloadedData, at: fileURL)
            return downloadedData
        } catch {
            inFlightTasks[url] = nil
            throw error
        }
    }
}

private extension RemoteImageDataCache {
    func validDiskData(at fileURL: URL, now: Date = Date()) -> Data? {
        let fileManager = FileManager.default
        guard
            let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
            let modifiedAt = attributes[.modificationDate] as? Date,
            now.timeIntervalSince(modifiedAt) <= Self.diskLifetime,
            let data = try? Data(contentsOf: fileURL),
            !data.isEmpty,
            UIImage(data: data) != nil
        else {
            try? fileManager.removeItem(at: fileURL)
            return nil
        }

        return data
    }

    func storeInMemory(_ data: Data, for url: URL) {
        memoryCache.setObject(
            data as NSData,
            forKey: url as NSURL,
            cost: data.count
        )
    }

    func storeOnDisk(_ data: Data, at fileURL: URL) {
        guard data.count <= Self.maximumImageByteCount else { return }

        try? FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: .atomic)
    }

    func diskFileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let fileName = digest.map { String(format: "%02x", $0) }.joined()
        return directoryURL.appendingPathComponent(fileName)
    }

    nonisolated static func downloadData(from url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw RemoteImageCacheError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw RemoteImageCacheError.httpStatus(httpResponse.statusCode)
        }
        guard
            !data.isEmpty,
            data.count <= maximumImageByteCount,
            UIImage(data: data) != nil
        else {
            throw RemoteImageCacheError.invalidImageData
        }

        return data
    }
}

nonisolated private enum RemoteImageCacheError: Error, Sendable {
    case invalidResponse
    case httpStatus(Int)
    case invalidImageData
}

/// `AsyncImage`와 같은 사용법을 유지하면서 앱이 관리하는 이미지 캐시를 사용합니다.
struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var image: UIImage?
    @State private var loadedURL: URL?

    var body: some View {
        Group {
            if loadedURL == url, let image {
                content(Image(uiImage: image))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            image = nil
            loadedURL = nil

            guard let data = try? await RemoteImageDataCache.shared.data(for: url) else {
                return
            }
            guard !Task.isCancelled, let decodedImage = UIImage(data: data) else {
                return
            }

            image = decodedImage
            loadedURL = url
        }
    }
}
