package com.mackywild.level_me

import android.os.*
import org.godotengine.godot.Godot
import org.godotengine.godot.GodotActivity
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONObject
import java.io.File
import java.util.concurrent.ConcurrentLinkedQueue

// Must run in :st01. Godot tears down its process when its host exits.
class BattleActivity : GodotActivity() {
    private val queue = ConcurrentLinkedQueue<String>()
    private val reply = Messenger(Handler(Looper.getMainLooper()) { msg ->
        queue.add(msg.data.getString("snapshot") ?: "error")
        true
    })
    private val host by lazy { intent.getParcelableExtra<Messenger>("host") }
    private val pack by lazy { File(filesDir, "st01.pck") }

    override fun onCreate(state: Bundle?) {
        assets.open("st01.pck").use { source ->
            pack.outputStream().use { source.copyTo(it) }
        }
        queue.add(intent.getStringExtra("snapshot") ?: "error")
        super.onCreate(state)
        if (state != null || host?.binder?.isBinderAlive != true) finish()
    }

    override fun onDestroy() {
        super.onDestroy()
        // Godot 4.5 keeps its native engine and plugin registry for the lifetime
        // of the process. Never reuse a Bridge bound to the previous Activity.
        if (isFinishing && packageManager.getActivityInfo(componentName, 0).processName == "$packageName:st01") {
            android.os.Process.killProcess(android.os.Process.myPid())
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        setResult(RESULT_OK)
        finish()
    }

    override fun getCommandLine() = mutableListOf("--main-pack", pack.absolutePath)
    override fun getHostPlugins(engine: Godot): Set<GodotPlugin> = setOf(Bridge(engine))

    inner class Bridge(engine: Godot) : GodotPlugin(engine) {
        override fun getPluginName() = "LevelBattle"
        @UsedByGodot fun pollSnapshot(): String = queue.poll() ?: ""
        @UsedByGodot fun leave(ok: Boolean) {
            this@BattleActivity.runOnUiThread {
                setResult(if (ok) RESULT_OK else RESULT_CANCELED)
                finish()
            }
        }
        @UsedByGodot fun submitTurn(text: String) {
            val input = JSONObject(text)
            val message = Message.obtain()
            message.replyTo = reply
            for (key in listOf("session", "command")) message.data.putString(key, input.getString(key))
            for (key in listOf("generation", "battle", "turn", "request")) {
                message.data.putLong(key, input.getLong(key))
            }
            try {
                host?.send(message)
            } catch (_: RemoteException) {
                leave(false)
            }
        }
    }
}
