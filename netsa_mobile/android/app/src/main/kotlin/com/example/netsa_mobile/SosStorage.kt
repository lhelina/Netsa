package com.example.netsa_mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject

data class EmergencyContact(
    val name: String,
    val phone: String,
)

data class SosNativeConfig(
    val lGestureEnabled: Boolean = true,
    val lockScreenPadEnabled: Boolean = false,
    val volumePatternEnabled: Boolean = true,
    val volumePattern: String = "Down ×3",
    val powerPatternEnabled: Boolean = true,
    val powerPressCount: Int = 5,
    val includeLocation: Boolean = true,
    val protectionActive: Boolean = false,
    val customMessage: String = "SOS! I need urgent help. Please check my location:",
) {
    fun toMap(): Map<String, Any> = mapOf(
        "lGestureEnabled" to lGestureEnabled,
        "lockScreenPadEnabled" to lockScreenPadEnabled,
        "volumePatternEnabled" to volumePatternEnabled,
        "volumePattern" to volumePattern,
        "powerPatternEnabled" to powerPatternEnabled,
        "powerPressCount" to powerPressCount,
        "includeLocation" to includeLocation,
        "protectionActive" to protectionActive,
        "customMessage" to customMessage,
    )

    fun toJson(): JSONObject = JSONObject().apply {
        put("lGestureEnabled", lGestureEnabled)
        put("lockScreenPadEnabled", lockScreenPadEnabled)
        put("volumePatternEnabled", volumePatternEnabled)
        put("volumePattern", volumePattern)
        put("powerPatternEnabled", powerPatternEnabled)
        put("powerPressCount", powerPressCount)
        put("includeLocation", includeLocation)
        put("protectionActive", protectionActive)
        put("customMessage", customMessage)
    }

    companion object {
        fun fromJson(obj: JSONObject): SosNativeConfig = SosNativeConfig(
            lGestureEnabled = obj.optBoolean("lGestureEnabled", true),
            lockScreenPadEnabled = obj.optBoolean("lockScreenPadEnabled", false),
            volumePatternEnabled = obj.optBoolean("volumePatternEnabled", true),
            volumePattern = obj.optString("volumePattern", "Down ×3"),
            powerPatternEnabled = obj.optBoolean("powerPatternEnabled", true),
            powerPressCount = obj.optInt("powerPressCount", 5).coerceIn(3, 7),
            includeLocation = obj.optBoolean("includeLocation", true),
            protectionActive = obj.optBoolean("protectionActive", false),
            customMessage = obj.optString(
                "customMessage",
                "SOS! I need urgent help. Please check my location:",
            ),
        )

        fun fromMap(map: Map<*, *>): SosNativeConfig = SosNativeConfig(
            lGestureEnabled = (map["lGestureEnabled"] as? Boolean) ?: true,
            lockScreenPadEnabled = (map["lockScreenPadEnabled"] as? Boolean) ?: false,
            volumePatternEnabled = (map["volumePatternEnabled"] as? Boolean) ?: true,
            volumePattern = (map["volumePattern"] as? String) ?: "Down ×3",
            powerPatternEnabled = (map["powerPatternEnabled"] as? Boolean) ?: true,
            powerPressCount = ((map["powerPressCount"] as? Number)?.toInt() ?: 5).coerceIn(3, 7),
            includeLocation = (map["includeLocation"] as? Boolean) ?: true,
            protectionActive = (map["protectionActive"] as? Boolean) ?: false,
            customMessage = (map["customMessage"] as? String)
                ?: "SOS! I need urgent help. Please check my location:",
        )
    }
}

object SosEventBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    var eventSink: EventChannel.EventSink? = null

    fun emit(payload: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}

object SosStorage {
    private const val PREFS_NAME = "netsa_sos_prefs"
    private const val KEY_CONTACTS_JSON = "contacts_json"
    private const val KEY_CONFIG_JSON = "config_json"
    private const val KEY_LAST_DISPATCH_JSON = "last_dispatch_json"
    private const val KEY_LANGUAGE = "app_language"

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveContactsJson(context: Context, json: String) {
        prefs(context).edit().putString(KEY_CONTACTS_JSON, json).apply()
    }

    fun loadContactsJson(context: Context): String =
        prefs(context).getString(KEY_CONTACTS_JSON, "[]") ?: "[]"

    fun loadContacts(context: Context): List<EmergencyContact> =
        parseContacts(loadContactsJson(context))

    fun parseContacts(json: String): List<EmergencyContact> {
        if (json.isBlank()) return emptyList()
        return try {
            val array = JSONArray(json)
            buildList {
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val phone = obj.optString("phone_number", "").trim()
                    if (phone.isNotEmpty()) {
                        add(
                            EmergencyContact(
                                name = obj.optString("contact_name", "Trusted contact").trim(),
                                phone = phone,
                            ),
                        )
                    }
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun saveConfig(context: Context, config: SosNativeConfig) {
        prefs(context).edit().putString(KEY_CONFIG_JSON, config.toJson().toString()).apply()
    }

    fun loadConfig(context: Context): SosNativeConfig {
        val raw = prefs(context).getString(KEY_CONFIG_JSON, null) ?: return SosNativeConfig()
        return try {
            SosNativeConfig.fromJson(JSONObject(raw))
        } catch (_: Exception) {
            SosNativeConfig()
        }
    }

    fun saveLastDispatch(context: Context, payload: Map<String, Any?>) {
        val obj = JSONObject()
        for ((k, v) in payload) {
            if (v != null) obj.put(k, v)
        }
        prefs(context).edit().putString(KEY_LAST_DISPATCH_JSON, obj.toString()).apply()
    }

    fun saveLanguage(context: Context, language: String) {
        prefs(context).edit().putString(KEY_LANGUAGE, language).apply()
    }

    fun loadLanguage(context: Context): String =
        prefs(context).getString(KEY_LANGUAGE, "English") ?: "English"

    fun loadLastDispatch(context: Context): Map<String, Any?>? {
        val raw = prefs(context).getString(KEY_LAST_DISPATCH_JSON, null) ?: return null
        return try {
            val obj = JSONObject(raw)
            buildMap {
                val keys = obj.keys()
                while (keys.hasNext()) {
                    val key = keys.next()
                    put(key, obj.get(key))
                }
            }
        } catch (_: Exception) {
            null
        }
    }
}
