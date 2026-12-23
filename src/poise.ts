import { invoke } from "@tauri-apps/api/core";

/** Typed bridge to the Gate 0 native Android plugin (`app.tauri.poise`). */

export interface PickedImage {
  cancelled: boolean;
  sourceUri?: string;
  /** App-private downsampled copy (filesDir/poise/reference.jpg). */
  imagePath?: string;
  width?: number;
  height?: number;
  aspectRatio?: number;
  previewDataUrl?: string;
  copiedBytes?: number;
}

export interface OverlayPermissionState {
  granted: boolean;
  canDrawOverlays: boolean;
}

export interface Diagnostics {
  serviceRunning: boolean;
  overlayAttached: boolean;
  windowType: number;
  windowTypeName: string;
  windowFlags: number;
  windowFlagsHex: string;
  windowFlagNames: string;
  windowWidthPx: number;
  windowHeightPx: number;
  windowXpx: number;
  windowYpx: number;
  windowAlpha: number;
  imageAlpha: number;
  locked: boolean;
  hidden: boolean;
  imagePath: string;
  imageWidthPx: number;
  imageHeightPx: number;
  resolvedCameraComponent: string;
  lastError: string;
  lastEvent: string;
  overlayPermissionGranted: boolean;
  packageName: string;
  targetSdk: number;
  deviceSdk: number;
}

export interface CameraLaunch {
  launched: boolean;
  action: string;
  resolvedComponent: string;
}

const cmd = <T>(name: string, args?: Record<string, unknown>) =>
  invoke<T>(`plugin:poise|${name}`, args);

export const pickLocalImage = () => cmd<PickedImage>("pick_local_image");

export const checkOverlayPermission = () =>
  cmd<OverlayPermissionState>("check_overlay_permission");

export const requestOverlayPermission = () =>
  cmd<OverlayPermissionState>("request_overlay_permission");

export const startOverlaySession = (imagePath: string, opacity: number, poseLabel?: string) =>
  cmd<{ started: boolean; imagePath: string; opacity: number; poseLabel?: string }>(
    "start_overlay_session",
    { imagePath, opacity, poseLabel: poseLabel ?? "" },
  );

export const stopOverlaySession = () =>
  cmd<{ stopped: boolean }>("stop_overlay_session");

export const launchStillImageCamera = () =>
  cmd<CameraLaunch>("launch_still_image_camera");

export const getLastDiagnostics = () => cmd<Diagnostics>("get_last_diagnostics");

// ---------- Phase 3: library, DB, shares ----------

export type PhotoStatus = "pending" | "rejected" | "wishlisted" | "recreate_selected" | "recreated";
export type SourceType = "local" | "share" | "pinterest";

export interface PhotoItem {
  id: string;
  sourceType: SourceType;
  sourceId: string;
  imagePath: string;
  thumbnailPath: string;
  aspectRatio: number;
  status: PhotoStatus;
  importedAt: number;
  lastActionAt: number;
  shuffleBatchId: string;
  queuePosition: number;
  /** Runtime-only preview data URL (not persisted). */
  previewUrl?: string;
}

export interface StoredMedia {
  id: string;
  sourceType: SourceType;
  sourceId: string;
  imagePath: string;
  thumbnailPath: string;
  width: number;
  height: number;
  aspectRatio: number;
  duplicate: boolean;
}

export interface PickMultipleResult {
  cancelled: boolean;
  items: StoredMedia[];
  importedCount: number;
  duplicateCount: number;
  firstError?: string;
}

export interface DbState {
  items: PhotoItem[];
  overlayOpacity: number;
}

export type PendingShare =
  | ({ kind: "image" } & StoredMedia)
  | { kind: "text"; text: string }
  | { kind: "error"; message?: string };

export const pickMultipleImages = () => cmd<PickMultipleResult>("pick_multiple_images");

export const getPreviews = (paths: string[]) =>
  cmd<{ previews: { path: string; dataUrl: string }[] }>("get_previews", { paths });

export const dbLoadState = () => cmd<DbState>("db_load_state");

export const dbUpsertItem = (item: PhotoItem) =>
  cmd<{ saved: boolean; id: string }>("db_upsert_item", {
    id: item.id,
    sourceType: item.sourceType,
    sourceId: item.sourceId,
    imagePath: item.imagePath,
    thumbnailPath: item.thumbnailPath,
    aspectRatio: item.aspectRatio,
    status: item.status,
    importedAt: item.importedAt,
    lastActionAt: item.lastActionAt,
    shuffleBatchId: item.shuffleBatchId,
    queuePosition: item.queuePosition,
  });

export const dbDeleteItem = (id: string) => cmd<{ deleted: boolean }>("db_delete_item", { id });

export const dbClearAll = () => cmd<{ cleared: boolean }>("db_clear_all");

export const dbSetOverlayOpacity = (opacity: number) =>
  cmd<{ saved: boolean; opacity: number }>("db_set_overlay_opacity", { opacity });

export const getPendingShares = () =>
  cmd<{ shares: PendingShare[] }>("get_pending_shares");
