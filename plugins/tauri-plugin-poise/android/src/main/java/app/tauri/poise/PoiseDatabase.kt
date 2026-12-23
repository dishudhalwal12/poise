package app.tauri.poise

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import app.tauri.plugin.JSObject
import org.json.JSONArray
import org.json.JSONObject

/**
 * Phase 3 local persistence: a real SQLite database (via the framework
 * `SQLiteOpenHelper`, no extra dependencies) owned by the native plugin.
 *
 * Tables:
 * - `photo_items` — the PRD `PhotoItem` record (id, sourceType, sourceId,
 *   imageUri, thumbnailUri, aspectRatio, status, importedAt, lastActionAt,
 *   shuffleBatchId, queuePosition).
 * - `overlay_prefs` — single-row `OverlayPreferences` (opacity for now;
 *   position/scale are per-session gestures in Gate 0).
 *
 * All writes are synchronous and serialized (JS calls are infrequent:
 * import + one upsert per swipe/action).
 */
class PoiseDatabase(context: Context) :
    SQLiteOpenHelper(context, "poise.db", null, 1) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE photo_items (
                id TEXT PRIMARY KEY,
                source_type TEXT NOT NULL,
                source_id TEXT NOT NULL,
                image_path TEXT NOT NULL,
                thumbnail_path TEXT NOT NULL,
                aspect_ratio REAL NOT NULL,
                status TEXT NOT NULL,
                imported_at INTEGER NOT NULL,
                last_action_at INTEGER NOT NULL,
                shuffle_batch_id TEXT NOT NULL,
                queue_position INTEGER NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE overlay_prefs (
                id INTEGER PRIMARY KEY,
                opacity REAL NOT NULL
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        db.execSQL("DROP TABLE IF EXISTS photo_items")
        db.execSQL("DROP TABLE IF EXISTS overlay_prefs")
        onCreate(db)
    }

    @Synchronized
    fun loadState(): JSObject {
        val out = JSObject()
        val items = JSONArray()
        readableDatabase.query(
            "photo_items", null, null, null, null, null,
            "shuffle_batch_id DESC, queue_position ASC, imported_at ASC",
        ).use { c ->
            while (c.moveToNext()) {
                val o = JSONObject()
                o.put("id", c.getString(0))
                o.put("sourceType", c.getString(1))
                o.put("sourceId", c.getString(2))
                o.put("imagePath", c.getString(3))
                o.put("thumbnailPath", c.getString(4))
                o.put("aspectRatio", c.getDouble(5))
                o.put("status", c.getString(6))
                o.put("importedAt", c.getLong(7))
                o.put("lastActionAt", c.getLong(8))
                o.put("shuffleBatchId", c.getString(9))
                o.put("queuePosition", c.getInt(10))
                items.put(o)
            }
        }
        out.put("items", items)
        var opacity = 0.5
        readableDatabase.query(
            "overlay_prefs", arrayOf("opacity"), "id = 1", null, null, null, null,
        ).use { c ->
            if (c.moveToFirst()) opacity = c.getDouble(0)
        }
        out.put("overlayOpacity", opacity)
        return out
    }

    @Synchronized
    fun upsertItem(item: JSONObject) {
        val v = ContentValues().apply {
            put("id", item.optString("id"))
            put("source_type", item.optString("sourceType", "local"))
            put("source_id", item.optString("sourceId", item.optString("id")))
            put("image_path", item.optString("imagePath"))
            put("thumbnail_path", item.optString("thumbnailPath"))
            put("aspect_ratio", item.optDouble("aspectRatio", 1.0))
            put("status", item.optString("status", "pending"))
            put("imported_at", item.optLong("importedAt"))
            put("last_action_at", item.optLong("lastActionAt"))
            put("shuffle_batch_id", item.optString("shuffleBatchId", ""))
            put("queue_position", item.optInt("queuePosition", 0))
        }
        writableDatabase.insertWithOnConflict(
            "photo_items", null, v, SQLiteDatabase.CONFLICT_REPLACE,
        )
    }

    @Synchronized
    fun deleteItem(id: String) {
        writableDatabase.delete("photo_items", "id = ?", arrayOf(id))
    }

    @Synchronized
    fun clearAll() {
        writableDatabase.delete("photo_items", null, null)
        // overlay_prefs intentionally retained (device preference, not library data)
    }

    @Synchronized
    fun setOverlayOpacity(opacity: Double) {
        val v = ContentValues().apply {
            put("id", 1)
            put("opacity", opacity.coerceIn(0.0, 1.0))
        }
        writableDatabase.insertWithOnConflict(
            "overlay_prefs", null, v, SQLiteDatabase.CONFLICT_REPLACE,
        )
    }
}
