import Foundation
import PhotosUI
import UniformTypeIdentifiers
import SQLite3
import SwiftRs
import Tauri
import UIKit
import CryptoKit

// MARK: - Argument / result payloads (mirror the Kotlin plugin shapes)

struct StartOverlayArgs: Decodable {
  let imagePath: String
  let opacity: Double
  let poseLabel: String?
}

struct GetPreviewsArgs: Decodable {
  let paths: [String]
}

struct UpsertItemArgs: Decodable {
  let id: String
  let sourceType: String
  let sourceId: String
  let imagePath: String
  let thumbnailPath: String
  let aspectRatio: Double
  let status: String
  let importedAt: Int64
  let lastActionAt: Int64
  let shuffleBatchId: String
  let queuePosition: Int64
}

struct DeleteItemArgs: Decodable {
  let id: String
}

struct SetOpacityArgs: Decodable {
  let opacity: Double
}

struct StoredItem: Encodable {
  let id: String
  let sourceType: String
  let sourceId: String
  let imagePath: String
  let thumbnailPath: String
  let width: Int
  let height: Int
  let aspectRatio: Double
  let duplicate: Bool
}

struct PickMultipleResult: Encodable {
  let cancelled: Bool
  let items: [StoredItem]
  let importedCount: Int
  let duplicateCount: Int
  let firstError: String?
}

struct SinglePickResult: Encodable {
  let cancelled: Bool
  let sourceUri: String
  let imagePath: String
  let width: Int
  let height: Int
  let aspectRatio: Double
  let previewDataUrl: String
  let copiedBytes: Int
}

struct PreviewOut: Encodable {
  let path: String
  let dataUrl: String
}

struct PreviewsResult: Encodable {
  let previews: [PreviewOut]
}

struct DbItem: Encodable {
  let id: String
  let sourceType: String
  let sourceId: String
  let imagePath: String
  let thumbnailPath: String
  let aspectRatio: Double
  let status: String
  let importedAt: Int64
  let lastActionAt: Int64
  let shuffleBatchId: String
  let queuePosition: Int64
}

struct DbState: Encodable {
  let items: [DbItem]
  let overlayOpacity: Double
}

struct AckResult: Encodable {
  let saved: Bool
  let id: String?
  let deleted: Bool?
  let cleared: Bool?
  let opacity: Double?
}

struct PermissionResult: Encodable {
  let granted: Bool
  let canDrawOverlays: Bool
}

struct ShareItem: Encodable {
  let kind: String
  let text: String?
}

struct SharesResult: Encodable {
  let shares: [ShareItem]
}

struct DiagnosticsResult: Encodable {
  let serviceRunning: Bool
  let overlayAttached: Bool
  let windowType: Int
  let windowTypeName: String
  let windowFlags: Int
  let windowFlagsHex: String
  let windowFlagNames: String
  let windowWidthPx: Int
  let windowHeightPx: Int
  let windowXpx: Int
  let windowYpx: Int
  let windowAlpha: Double
  let imageAlpha: Double
  let locked: Bool
  let hidden: Bool
  let imagePath: String
  let imageWidthPx: Int
  let imageHeightPx: Int
  let resolvedCameraComponent: String
  let lastError: String
  let lastEvent: String
  let overlayPermissionGranted: Bool
  let packageName: String
  let targetSdk: Int
  let deviceSdk: Int
  let poseLabel: String
}

// MARK: - SQLite store (same schema as the Kotlin PoiseDatabase)

final class PoiseDB {
  private var db: OpaquePointer?

  init() {
    let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let path = dir.appendingPathComponent("poise.db").path
    if sqlite3_open(path, &db) != SQLITE_OK {
      db = nil
      return
    }
    exec("""
      CREATE TABLE IF NOT EXISTS photo_items (
        id TEXT PRIMARY KEY, source_type TEXT NOT NULL, source_id TEXT NOT NULL,
        image_path TEXT NOT NULL, thumbnail_path TEXT NOT NULL, aspect_ratio REAL NOT NULL,
        status TEXT NOT NULL, imported_at INTEGER NOT NULL, last_action_at INTEGER NOT NULL,
        shuffle_batch_id TEXT NOT NULL, queue_position INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS overlay_prefs (
        id INTEGER PRIMARY KEY, opacity REAL NOT NULL);
    """)
  }

  private func exec(_ sql: String) {
    var err: UnsafeMutablePointer<CChar>?
    sqlite3_exec(db, sql, nil, nil, &err)
    if let err = err { sqlite3_free(err) }
  }

  private func text(_ stmt: OpaquePointer?, _ i: Int32) -> String {
    guard let stmt = stmt, let ptr = sqlite3_column_text(stmt, i) else { return "" }
    return String(cString: ptr)
  }

  func loadState() -> DbState {
    var items: [DbItem] = []
    var stmt: OpaquePointer?
    let sql = "SELECT id,source_type,source_id,image_path,thumbnail_path,aspect_ratio,status,imported_at,last_action_at,shuffle_batch_id,queue_position FROM photo_items ORDER BY shuffle_batch_id DESC, queue_position ASC, imported_at ASC"
    if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
      while sqlite3_step(stmt) == SQLITE_ROW {
        items.append(DbItem(
          id: text(stmt, 0), sourceType: text(stmt, 1), sourceId: text(stmt, 2),
          imagePath: text(stmt, 3), thumbnailPath: text(stmt, 4),
          aspectRatio: sqlite3_column_double(stmt, 5), status: text(stmt, 6),
          importedAt: sqlite3_column_int64(stmt, 7), lastActionAt: sqlite3_column_int64(stmt, 8),
          shuffleBatchId: text(stmt, 9), queuePosition: sqlite3_column_int64(stmt, 10)))
      }
    }
    sqlite3_finalize(stmt)
    var opacity = 0.5
    var stmt2: OpaquePointer?
    if sqlite3_prepare_v2(db, "SELECT opacity FROM overlay_prefs WHERE id=1", -1, &stmt2, nil) == SQLITE_OK,
       sqlite3_step(stmt2) == SQLITE_ROW {
      opacity = sqlite3_column_double(stmt2, 0)
    }
    sqlite3_finalize(stmt2)
    return DbState(items: items, overlayOpacity: opacity)
  }

  func upsert(_ a: UpsertItemArgs) {
    var stmt: OpaquePointer?
    let sql = "INSERT INTO photo_items VALUES (?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET source_type=excluded.source_type,source_id=excluded.source_id,image_path=excluded.image_path,thumbnail_path=excluded.thumbnail_path,aspect_ratio=excluded.aspect_ratio,status=excluded.status,imported_at=excluded.imported_at,last_action_at=excluded.last_action_at,shuffle_batch_id=excluded.shuffle_batch_id,queue_position=excluded.queue_position"
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
    defer { sqlite3_finalize(stmt) }
    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    sqlite3_bind_text(stmt, 1, a.id, -1, transient)
    sqlite3_bind_text(stmt, 2, a.sourceType, -1, transient)
    sqlite3_bind_text(stmt, 3, a.sourceId, -1, transient)
    sqlite3_bind_text(stmt, 4, a.imagePath, -1, transient)
    sqlite3_bind_text(stmt, 5, a.thumbnailPath, -1, transient)
    sqlite3_bind_double(stmt, 6, a.aspectRatio)
    sqlite3_bind_text(stmt, 7, a.status, -1, transient)
    sqlite3_bind_int64(stmt, 8, a.importedAt)
    sqlite3_bind_int64(stmt, 9, a.lastActionAt)
    sqlite3_bind_text(stmt, 10, a.shuffleBatchId, -1, transient)
    sqlite3_bind_int64(stmt, 11, a.queuePosition)
    sqlite3_step(stmt)
  }

  func deleteItem(_ id: String) {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, "DELETE FROM photo_items WHERE id=?", -1, &stmt, nil) == SQLITE_OK else { return }
    defer { sqlite3_finalize(stmt) }
    sqlite3_bind_text(stmt, 1, id, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    sqlite3_step(stmt)
  }

  func clearAll() {
    exec("DELETE FROM photo_items")
    let lib = documentsDir().appendingPathComponent("library")
    try? FileManager.default.removeItem(at: lib)
  }

  func setOpacity(_ opacity: Double) {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO overlay_prefs VALUES (1,?)", -1, &stmt, nil) == SQLITE_OK else { return }
    defer { sqlite3_finalize(stmt) }
    sqlite3_bind_double(stmt, 1, min(1.0, max(0.0, opacity)))
    sqlite3_step(stmt)
  }
}

// MARK: - Image helpers

func documentsDir() -> URL {
  FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
}

func normalizedImage(_ image: UIImage) -> UIImage {
  if image.imageOrientation == .up { return image }
  let swapped = image.imageOrientation == .left || image.imageOrientation == .right ||
    image.imageOrientation == .leftMirrored || image.imageOrientation == .rightMirrored
  let size = swapped ? CGSize(width: image.size.height, height: image.size.width) : image.size
  let format = UIGraphicsImageRendererFormat()
  format.scale = image.scale
  return UIGraphicsImageRenderer(size: size, format: format).image { _ in
    image.draw(in: CGRect(origin: .zero, size: size))
  }
}

func scaledImage(_ image: UIImage, maxDim: CGFloat) -> UIImage {
  let longest = max(image.size.width, image.size.height)
  if longest <= maxDim { return image }
  let scale = maxDim / longest
  let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
  let format = UIGraphicsImageRendererFormat()
  format.scale = image.scale
  return UIGraphicsImageRenderer(size: size, format: format).image { _ in
    image.draw(in: CGRect(origin: .zero, size: size))
  }
}

func storeImage(data: Data, sourceType: String) throws -> StoredItem {
  let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  let fm = FileManager.default
  let libDir = documentsDir().appendingPathComponent("library")
  let thumbDir = libDir.appendingPathComponent("thumbs")
  try fm.createDirectory(at: thumbDir, withIntermediateDirectories: true)
  let full = libDir.appendingPathComponent("\(sha).jpg")
  let thumb = thumbDir.appendingPathComponent("\(sha).jpg")
  let duplicate = fm.fileExists(atPath: full.path) && fm.fileExists(atPath: thumb.path)
  var width = 0
  var height = 0
  if duplicate {
    if let img = UIImage(contentsOfFile: full.path) {
      width = Int((img.size.width * img.scale).rounded())
      height = Int((img.size.height * img.scale).rounded())
    }
  } else {
    guard let raw = UIImage(data: data) else {
      throw NSError(domain: "PoisePlugin", code: 1, userInfo: [NSLocalizedDescriptionKey: "Not a decodable image"])
    }
    let img = normalizedImage(raw)
    width = Int((img.size.width * img.scale).rounded())
    height = Int((img.size.height * img.scale).rounded())
    guard let jpg = img.jpegData(compressionQuality: 0.9) else {
      throw NSError(domain: "PoisePlugin", code: 2, userInfo: [NSLocalizedDescriptionKey: "JPEG encode failed"])
    }
    try jpg.write(to: full)
    let small = scaledImage(img, maxDim: 512)
    if let tjpg = small.jpegData(compressionQuality: 0.82) {
      try tjpg.write(to: thumb)
    }
  }
  let aspect = height > 0 ? Double(width) / Double(height) : 1.0
  return StoredItem(
    id: sha, sourceType: sourceType, sourceId: sha,
    imagePath: full.path, thumbnailPath: thumb.path,
    width: width, height: height, aspectRatio: aspect, duplicate: duplicate)
}

func previewDataUrl(path: String) -> String? {
  guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
        let img = UIImage(data: data) else { return nil }
  let small = scaledImage(img, maxDim: 480)
  guard let jpg = small.jpegData(compressionQuality: 0.72) else { return nil }
  return "data:image/jpeg;base64," + jpg.base64EncodedString()
}

// MARK: - Picker delegate

final class PickerDelegate: NSObject, PHPickerViewControllerDelegate {
  var onFinish: (([Data]) -> Void)?

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard !results.isEmpty else {
      onFinish?([])
      return
    }
    let group = DispatchGroup()
    var datas: [Int: Data] = [:]
    for (index, result) in results.enumerated() {
      let provider = result.itemProvider
      group.enter()
      provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
        if let data = data { datas[index] = data }
        group.leave()
      }
    }
    group.notify(queue: .global(qos: .userInitiated)) { [weak self] in
      let ordered = datas.keys.sorted().compactMap { datas[$0] }
      self?.onFinish?(ordered)
    }
  }
}

// MARK: - Plugin

class PoisePlugin: Plugin {
  private lazy var db = PoiseDB()
  private var pickerDelegate: PickerDelegate?

  private func presentPicker(invoke: Invoke, multiple: Bool, completion: @escaping ([Data]) -> Void) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let vc = invoke.presentingViewController() else {
        invoke.reject("No view controller available to present the picker")
        return
      }
      var config = PHPickerConfiguration(photoLibrary: .shared())
      config.selectionLimit = multiple ? 0 : 1
      config.filter = .images
      let picker = PHPickerViewController(configuration: config)
      let delegate = PickerDelegate()
      delegate.onFinish = completion
      self.pickerDelegate = delegate
      picker.delegate = delegate
      vc.present(picker, animated: true)
    }
  }

  // Picker (single, Gate 0 shape)
  @objc public func pickLocalImage(_ invoke: Invoke) {
    presentPicker(invoke: invoke, multiple: false) { datas in
      guard let data = datas.first else {
        invoke.resolve(SinglePickResult(
          cancelled: true, sourceUri: "", imagePath: "", width: 0, height: 0,
          aspectRatio: 0, previewDataUrl: "", copiedBytes: 0))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let stored = try storeImage(data: data, sourceType: "local")
          // Single-pick historically wrote files/poise/reference.jpg; the
          // library copy serves the same purpose on iOS.
          let size = (try? Data(contentsOf: URL(fileURLWithPath: stored.imagePath)).count) ?? 0
          let preview = previewDataUrl(path: stored.thumbnailPath) ?? ""
          DispatchQueue.main.async {
            invoke.resolve(SinglePickResult(
              cancelled: false, sourceUri: "", imagePath: stored.imagePath,
              width: stored.width, height: stored.height, aspectRatio: stored.aspectRatio,
              previewDataUrl: preview, copiedBytes: size))
          }
        } catch {
          DispatchQueue.main.async { invoke.reject(error.localizedDescription) }
        }
      }
    }
  }

  // Picker (multi)
  @objc public func pickMultipleImages(_ invoke: Invoke) {
    presentPicker(invoke: invoke, multiple: true) { datas in
      guard !datas.isEmpty else {
        invoke.resolve(PickMultipleResult(cancelled: true, items: [], importedCount: 0, duplicateCount: 0, firstError: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        var items: [StoredItem] = []
        var duplicates = 0
        var firstError: String?
        for data in datas {
          do {
            let stored = try storeImage(data: data, sourceType: "local")
            if stored.duplicate { duplicates += 1 }
            items.append(stored)
          } catch {
            if firstError == nil { firstError = error.localizedDescription }
          }
        }
        let result = PickMultipleResult(cancelled: false, items: items, importedCount: items.count, duplicateCount: duplicates, firstError: firstError)
        DispatchQueue.main.async { invoke.resolve(result) }
      }
    }
  }

  // Previews
  @objc public func getPreviews(_ invoke: Invoke) {
    do {
      let args = try invoke.parseArgs(GetPreviewsArgs.self)
      DispatchQueue.global(qos: .userInitiated).async {
        var out: [PreviewOut] = []
        for path in args.paths {
          if let url = previewDataUrl(path: path) {
            out.append(PreviewOut(path: path, dataUrl: url))
          }
        }
        DispatchQueue.main.async { invoke.resolve(PreviewsResult(previews: out)) }
      }
    } catch {
      invoke.reject(error.localizedDescription)
    }
  }

  // Database
  @objc public func dbLoadState(_ invoke: Invoke) {
    invoke.resolve(db.loadState())
  }

  @objc public func dbUpsertItem(_ invoke: Invoke) {
    do {
      let args = try invoke.parseArgs(UpsertItemArgs.self)
      db.upsert(args)
      invoke.resolve(AckResult(saved: true, id: args.id, deleted: nil, cleared: nil, opacity: nil))
    } catch {
      invoke.reject(error.localizedDescription)
    }
  }

  @objc public func dbDeleteItem(_ invoke: Invoke) {
    do {
      let args = try invoke.parseArgs(DeleteItemArgs.self)
      db.deleteItem(args.id)
      invoke.resolve(AckResult(saved: false, id: args.id, deleted: true, cleared: nil, opacity: nil))
    } catch {
      invoke.reject(error.localizedDescription)
    }
  }

  @objc public func dbClearAll(_ invoke: Invoke) {
    db.clearAll()
    invoke.resolve(AckResult(saved: false, id: nil, deleted: nil, cleared: true, opacity: nil))
  }

  @objc public func dbSetOverlayOpacity(_ invoke: Invoke) {
    do {
      let args = try invoke.parseArgs(SetOpacityArgs.self)
      db.setOpacity(args.opacity)
      invoke.resolve(AckResult(saved: true, id: nil, deleted: nil, cleared: nil, opacity: args.opacity))
    } catch {
      invoke.reject(error.localizedDescription)
    }
  }

  @objc public func getPendingShares(_ invoke: Invoke) {
    // Sharesheet intake on iOS needs URL-type / extension wiring that is
    // not part of this port yet; the Android app polls the same command.
    invoke.resolve(SharesResult(shares: []))
  }

  // Overlay + camera: Android-only by platform design.
  @objc public func checkOverlayPermission(_ invoke: Invoke) {
    invoke.resolve(PermissionResult(granted: false, canDrawOverlays: false))
  }

  @objc public func requestOverlayPermission(_ invoke: Invoke) {
    invoke.resolve(PermissionResult(granted: false, canDrawOverlays: false))
  }

  @objc public func startOverlaySession(_ invoke: Invoke) {
    invoke.reject("Overlay is Android-only: iOS has no system overlay API over other apps (see PRD scope).")
  }

  @objc public func stopOverlaySession(_ invoke: Invoke) {
    invoke.resolve(AckResult(saved: false, id: nil, deleted: nil, cleared: nil, opacity: nil))
  }

  @objc public func launchStillImageCamera(_ invoke: Invoke) {
    invoke.reject("Native camera handoff with overlay is Android-only: iOS cannot present a reference overlay over the Camera app.")
  }

  @objc public func getLastDiagnostics(_ invoke: Invoke) {
    let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    invoke.resolve(DiagnosticsResult(
      serviceRunning: false, overlayAttached: false,
      windowType: 0, windowTypeName: "unsupported-ios",
      windowFlags: 0, windowFlagsHex: "0x0", windowFlagNames: "",
      windowWidthPx: 0, windowHeightPx: 0, windowXpx: 0, windowYpx: 0,
      windowAlpha: 1.0, imageAlpha: 0.5, locked: false, hidden: false,
      imagePath: "", imageWidthPx: 0, imageHeightPx: 0,
      resolvedCameraComponent: "",
      lastError: "Overlay is Android-only",
      lastEvent: "ios diagnostics",
      overlayPermissionGranted: false,
      packageName: Bundle.main.bundleIdentifier ?? "com.poise.app",
      targetSdk: 0, deviceSdk: major, poseLabel: ""))
  }
}

@_cdecl("init_plugin_poise")
public func initPluginPoise() -> Plugin {
  return PoisePlugin()
}
