package com.example.local_data_sync

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), EventChannel.StreamHandler {
    private val connectivity by lazy { getSystemService(ConnectivityManager::class.java) }
    private val main = Handler(Looper.getMainLooper())
    private var events: EventChannel.EventSink? = null
    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = report()
        override fun onLost(network: Network) = report()
        private fun report() {
            main.post { events?.success(online()) }
        }
    }

    private fun online(): Boolean {
        val caps = connectivity.getNetworkCapabilities(connectivity.activeNetwork) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "field_visits/network").setMethodCallHandler { call, result ->
            if (call.method == "online") result.success(online()) else result.notImplemented()
        }
        EventChannel(messenger, "field_visits/network_changes").setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        connectivity.registerDefaultNetworkCallback(callback)
        events = sink
        sink.success(online())
    }

    override fun onCancel(arguments: Any?) {
        if (events != null) connectivity.unregisterNetworkCallback(callback)
        events = null
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        onCancel(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
