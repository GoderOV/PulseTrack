use std::fs;
use std::path::PathBuf;
use tauri::{LogicalSize, Manager, Size};

fn data_file_path(app: &tauri::AppHandle) -> Result<PathBuf, String> {
    let dir = app.path().app_data_dir().map_err(|e| e.to_string())?;
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    Ok(dir.join("pulsetrack_data.json"))
}

#[tauri::command]
fn load_app_data(app: tauri::AppHandle) -> Result<String, String> {
    let path = data_file_path(&app)?;
    if !path.exists() {
        return Ok(String::new());
    }
    fs::read_to_string(path).map_err(|e| e.to_string())
}

#[tauri::command]
fn save_app_data(app: tauri::AppHandle, json: String) -> Result<(), String> {
    let path = data_file_path(&app)?;
    fs::write(path, json).map_err(|e| e.to_string())
}

#[tauri::command]
fn set_window_orientation(app: tauri::AppHandle, vertical: bool) -> Result<(), String> {
    if let Some(win) = app.get_webview_window("main") {
        let _ = win.unmaximize();
        let size = if vertical {
            LogicalSize::new(460.0, 860.0)
        } else {
            LogicalSize::new(1380.0, 880.0)
        };
        win.set_size(Size::Logical(size)).map_err(|e| e.to_string())?;
        let _ = win.center();
    }
    Ok(())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![
            load_app_data,
            save_app_data,
            set_window_orientation
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
