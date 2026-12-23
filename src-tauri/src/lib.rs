// Poise Gate 0: the typed JS bridge (pick / overlay permission / overlay
// session / still-image camera / diagnostics) lives in the local
// `tauri-plugin-poise` crate (Rust commands -> Kotlin plugin). No other
// commands are registered in Gate 0.
#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_poise::init())
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
