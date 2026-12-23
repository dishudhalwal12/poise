const COMMANDS: &[&str] = &[
    "pick_local_image",
    "check_overlay_permission",
    "request_overlay_permission",
    "start_overlay_session",
    "stop_overlay_session",
    "launch_still_image_camera",
    "get_last_diagnostics",
    "pick_multiple_images",
    "get_previews",
    "db_load_state",
    "db_upsert_item",
    "db_delete_item",
    "db_clear_all",
    "db_set_overlay_opacity",
    "get_pending_shares",
];

fn main() {
    tauri_plugin::Builder::new(COMMANDS)
        .android_path("android")
        .ios_path("ios")
        .build();

    let target_os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    let mobile = target_os == "ios" || target_os == "android";
    alias("desktop", !mobile);
    alias("mobile", mobile);
    println!("cargo:rerun-if-changed=android");
    println!("cargo:rerun-if-changed=permissions");
}

fn alias(alias: &str, has_feature: bool) {
    println!("cargo:rustc-check-cfg=cfg({alias})");
    if has_feature {
        println!("cargo:rustc-cfg={alias}");
    }
}
