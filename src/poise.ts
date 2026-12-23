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

export const startOverlaySession = (imagePath: string, opacity: number) =>
  cmd<{ started: boolean; imagePath: string; opacity: number }>(
    "start_overlay_session",
    { imagePath, opacity },
  );

export const stopOverlaySession = () =>
  cmd<{ stopped: boolean }>("stop_overlay_session");

export const launchStillImageCamera = () =>
  cmd<CameraLaunch>("launch_still_image_camera");

export const getLastDiagnostics = () => cmd<Diagnostics>("get_last_diagnostics");
