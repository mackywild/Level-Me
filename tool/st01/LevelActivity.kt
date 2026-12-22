package com.mackywild.level_me

import android.content.Intent
import android.os.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

// The Flutter engine and save owner stay in this process.
class LevelActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var launch: MethodChannel.Result? = null
    private var session: String? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.mackywild.level_me/st01")
        channel.setMethodCallHandler { call, result ->
            if (call.method == "ueStudy") {
                val stage = when (call.arguments) {
                    "p01_main" -> 1
                    "p02_main" -> 2
                    "p03_main" -> 3
                    else -> 0
                }
                if (stage == 0 || launch != null) {
                    result.error("unavailable", null, null)
                } else try {
                    startActivity(Intent(Intent.ACTION_MAIN)
                        .addCategory(Intent.CATEGORY_LAUNCHER)
                        .setPackage("com.mackywild.levelmeue")
                        .putExtra("level_me_stage", stage)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
                    result.success(null)
                } catch (_: RuntimeException) {
                    result.error("unavailable", null, null)
                }
            } else if (call.method != "open") result.notImplemented()
            else if (launch != null) result.error("busy", null, null)
            else {
                launch = result
                channel.invokeMethod("attach", null, object : MethodChannel.Result {
                    override fun success(value: Any?) {
                        if (launch !== result) return
                        val snapshot = value as Map<*, *>
                        session = snapshot["session"] as String
                        try {
                            val intent = Intent(this@LevelActivity, BattleActivity::class.java)
                                .putExtra("host", Messenger(handler))
                                .putExtra("snapshot", encode(snapshot))
                            startActivityForResult(intent, BATTLE)
                        } catch (e: RuntimeException) {
                            complete(false)
                        }
                    }
                    override fun error(code: String, message: String?, details: Any?) = complete(false)
                    override fun notImplemented() = complete(false)
                })
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper()) { msg ->
        val data = msg.data
        val id = data.getString("session")
        if (id != null && id == session && msg.sendingUid == android.os.Process.myUid()) {
            val reply = msg.replyTo
            val input = data.keySet().associateWith { data.get(it) }
            channel.invokeMethod("command", input, object : MethodChannel.Result {
                override fun success(value: Any?) = send(encode(value as Map<*, *>))
                override fun error(code: String, message: String?, details: Any?) = send("error")
                override fun notImplemented() = send("error")
                private fun send(text: String) {
                    if (session != id) return
                    try {
                        reply.send(Message.obtain().apply { this.data.putString("snapshot", text) })
                    } catch (_: RemoteException) {
                        // The view closed while Dart committed the turn. Never replay it.
                    }
                }
            })
        }
        true
    }

    // Godot JSON parses numbers as doubles. Preserve full-width Dart counters.
    private fun encode(snapshot: Map<*, *>): String {
        val json = JSONObject()
        snapshot.forEach { (key, value) ->
            json.put(key as String, if (value is Number) value.toString() else value)
        }
        return json.toString()
    }

    private fun complete(ok: Boolean) {
        val pending = launch ?: return
        launch = null
        session?.let { channel.invokeMethod("detach", mapOf("session" to it)) }
        session = null
        if (ok) pending.success(null) else pending.error("unavailable", null, null)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == BATTLE) complete(resultCode == RESULT_OK)
        else super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        complete(false)
        channel.setMethodCallHandler(null)
        super.cleanUpFlutterEngine(engine)
    }

    companion object { private const val BATTLE = 4137 }
}
