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
    ) -> Result<serde_json::Value> {
        app.poise().call(
            "startOverlaySession",
            serde_json::json!({ "imagePath": image_path, "opacity": opacity }),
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
}

/// Build and initialize the plugin.
pub fn init<R: Runtime>() -> TauriPlugin<R, Option<serde_json::Value>> {
    tauri::plugin::Builder::<R, Option<serde_json::Value>>::new("poise")
        .setup(|app, _api| {
            #[cfg(target_os = "android")]
            let handle = _api.register_android_plugin(PLUGIN_IDENTIFIER, "PoisePlugin")?;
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
        ])
        .build()
}
