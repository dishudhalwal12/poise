//! Poise Gate 0 native Android plugin.
//!
//! JS commands are declared here (Rust) and proxied to Kotlin
//! (`app.tauri.poise.PoisePlugin`) via `run_mobile_plugin` on Android.
//! On desktop they resolve to a clear "Android only" error — Gate 0 is
//! Android-only by design (see PRD.md §16).

use tauri::{Manager, Runtime};
use tauri::plugin::TauriPlugin;

#[cfg(mobile)]
use tauri::plugin::PluginHandle;
#[cfg(target_os = "android")]
const PLUGIN_IDENTIFIER: &str = "app.tauri.poise";
#[cfg(target_os = "ios")]
tauri::ios_plugin_binding!(init_plugin_poise);

type Result<T> = std::result::Result<T, String>;

/// Managed state holding the mobile plugin handle (Android) / phantom (desktop).
pub struct Poise<R: Runtime> {
    #[cfg(not(mobile))]
    _marker: std::marker::PhantomData<fn() -> R>,
    #[cfg(mobile)]
    mobile_plugin_handle: PluginHandle<R>,
}

impl<R: Runtime> Poise<R> {
    fn call(&self, method: &str, args: serde_json::Value) -> Result<serde_json::Value> {
        #[cfg(mobile)]
        {
            self.mobile_plugin_handle
                .run_mobile_plugin(method, args)
                .map_err(|e| e.to_string())
        }
        #[cfg(not(mobile))]
        {
            let _ = (method, args);
            Err("Poise overlay plugin is Android-only (Gate 0)".to_string())
        }
    }
}

pub trait PoiseExt<R: Runtime> {
    fn poise(&self) -> &Poise<R>;
}

impl<R: Runtime, T: Manager<R>> PoiseExt<R> for T {
    fn poise(&self) -> &Poise<R> {
        self.state::<Poise<R>>().inner()
    }
}

mod commands {
    use super::{PoiseExt, Result};
    use tauri::{AppHandle, Runtime};

    #[tauri::command]
    pub async fn pick_local_image<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("pickLocalImage", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn check_overlay_permission<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("checkOverlayPermission", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn request_overlay_permission<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise()
            .call("requestOverlayPermission", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn start_overlay_session<R: Runtime>(
        app: AppHandle<R>,
        image_path: String,
        opacity: f64,
        pose_label: Option<String>,
    ) -> Result<serde_json::Value> {
        app.poise().call(
            "startOverlaySession",
            serde_json::json!({
                "imagePath": image_path,
                "opacity": opacity,
                "poseLabel": pose_label.unwrap_or_default(),
            }),
        )
    }

    #[tauri::command]
    pub async fn stop_overlay_session<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("stopOverlaySession", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn launch_still_image_camera<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise()
            .call("launchStillImageCamera", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn get_last_diagnostics<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("getLastDiagnostics", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn pick_multiple_images<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("pickMultipleImages", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn get_previews<R: Runtime>(
        app: AppHandle<R>,
        paths: Vec<String>,
    ) -> Result<serde_json::Value> {
        app.poise().call("getPreviews", serde_json::json!({ "paths": paths }))
    }

    #[tauri::command]
    pub async fn db_load_state<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("dbLoadState", serde_json::json!({}))
    }

    #[tauri::command]
    #[allow(clippy::too_many_arguments)]
    pub async fn db_upsert_item<R: Runtime>(
        app: AppHandle<R>,
        id: String,
        source_type: String,
        source_id: String,
        image_path: String,
        thumbnail_path: String,
        aspect_ratio: f64,
        status: String,
        imported_at: i64,
        last_action_at: i64,
        shuffle_batch_id: String,
        queue_position: i64,
    ) -> Result<serde_json::Value> {
        app.poise().call(
            "dbUpsertItem",
            serde_json::json!({
                "id": id, "sourceType": source_type, "sourceId": source_id,
                "imagePath": image_path, "thumbnailPath": thumbnail_path,
                "aspectRatio": aspect_ratio, "status": status,
                "importedAt": imported_at, "lastActionAt": last_action_at,
                "shuffleBatchId": shuffle_batch_id, "queuePosition": queue_position,
            }),
        )
    }

    #[tauri::command]
    pub async fn db_delete_item<R: Runtime>(
        app: AppHandle<R>,
        id: String,
    ) -> Result<serde_json::Value> {
        app.poise().call("dbDeleteItem", serde_json::json!({ "id": id }))
    }

    #[tauri::command]
    pub async fn db_clear_all<R: Runtime>(app: AppHandle<R>) -> Result<serde_json::Value> {
        app.poise().call("dbClearAll", serde_json::json!({}))
    }

    #[tauri::command]
    pub async fn db_set_overlay_opacity<R: Runtime>(
        app: AppHandle<R>,
        opacity: f64,
    ) -> Result<serde_json::Value> {
        app.poise()
            .call("dbSetOverlayOpacity", serde_json::json!({ "opacity": opacity }))
    }

    #[tauri::command]
    pub async fn get_pending_shares<R: Runtime>(
        app: AppHandle<R>,
    ) -> Result<serde_json::Value> {
        app.poise().call("getPendingShares", serde_json::json!({}))
    }
}

/// Build and initialize the plugin.
pub fn init<R: Runtime>() -> TauriPlugin<R, Option<serde_json::Value>> {
    tauri::plugin::Builder::<R, Option<serde_json::Value>>::new("poise")
        .setup(|app, _api| {
            #[cfg(target_os = "android")]
            let handle = _api.register_android_plugin(PLUGIN_IDENTIFIER, "PoisePlugin")?;
            #[cfg(target_os = "ios")]
            let handle = _api.register_ios_plugin(init_plugin_poise)?;
            app.manage(Poise {
                #[cfg(not(mobile))]
                _marker: std::marker::PhantomData::<fn() -> R>,
                #[cfg(mobile)]
                mobile_plugin_handle: handle,
            });
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            commands::pick_local_image,
            commands::check_overlay_permission,
            commands::request_overlay_permission,
            commands::start_overlay_session,
            commands::stop_overlay_session,
            commands::launch_still_image_camera,
            commands::get_last_diagnostics,
            commands::pick_multiple_images,
            commands::get_previews,
            commands::db_load_state,
            commands::db_upsert_item,
            commands::db_delete_item,
            commands::db_clear_all,
            commands::db_set_overlay_opacity,
            commands::get_pending_shares,
        ])
        .build()
}
