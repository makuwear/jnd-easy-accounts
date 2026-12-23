package com.jnd.easyaccounts.jnd_eazy_accounts

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStream
import java.util.UUID

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "jnd.easyaccounts/bluetooth_printer"
        private const val REQ_BT_PERMS = 4091
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    private var socket: BluetoothSocket? = null
    private var outputStream: OutputStream? = null
    private var connectedName: String? = null
    private var connectedAddress: String? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun getAdapter(): BluetoothAdapter? {
        val mgr = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return mgr?.adapter ?: @Suppress("DEPRECATION") BluetoothAdapter.getDefaultAdapter()
    }

    private fun hasBtPermissions(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED &&
                ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun requestBtPermissions() {
        val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        ActivityCompat.requestPermissions(this, perms, REQ_BT_PERMS)
    }

    @SuppressLint("MissingPermission")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> {
                    val adapter = getAdapter()
                    result.success(
                        mapOf(
                            "available" to (adapter != null),
                            "enabled" to (adapter?.isEnabled == true),
                            "connected" to (socket?.isConnected == true),
                            "deviceName" to connectedName,
                            "deviceAddress" to connectedAddress,
                        )
                    )
                }
                "requestEnable" -> {
                    val adapter = getAdapter()
                    if (adapter == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    if (!hasBtPermissions()) {
                        requestBtPermissions()
                    }
                    if (!adapter.isEnabled) {
                        startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE))
                    }
                    result.success(true)
                }
                "getPairedDevices" -> {
                    val adapter = getAdapter()
                    if (adapter == null) {
                        result.success(emptyList<Map<String, String>>())
                        return@setMethodCallHandler
                    }
                    if (!hasBtPermissions()) {
                        requestBtPermissions()
                        result.error("PERMISSION_REQUIRED", "Grant Bluetooth permission and tap again.", null)
                        return@setMethodCallHandler
                    }
                    val list = adapter.bondedDevices?.map { dev ->
                        mapOf("name" to (dev.name ?: "Printer"), "address" to dev.address)
                    } ?: emptyList()
                    result.success(list)
                }
                "scanDevices" -> {
                    val adapter = getAdapter()
                    if (adapter == null || !adapter.isEnabled) {
                        result.success(emptyList<Map<String, String>>())
                        return@setMethodCallHandler
                    }
                    if (!hasBtPermissions()) {
                        requestBtPermissions()
                        result.error("PERMISSION_REQUIRED", "Grant Bluetooth permission and tap Scan again.", null)
                        return@setMethodCallHandler
                    }
                    val found = linkedMapOf<String, Map<String, String>>()
                    val receiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context?, intent: Intent?) {
                            if (intent?.action == BluetoothDevice.ACTION_FOUND) {
                                val dev: BluetoothDevice? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                    intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
                                } else {
                                    @Suppress("DEPRECATION")
                                    intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                                }
                                if (dev != null && !dev.address.isNullOrEmpty()) {
                                    found[dev.address] = mapOf("name" to (dev.name ?: "BT Device"), "address" to dev.address)
                                }
                            }
                        }
                    }
                    registerReceiver(receiver, IntentFilter(BluetoothDevice.ACTION_FOUND))
                    if (adapter.isDiscovering) adapter.cancelDiscovery()
                    adapter.startDiscovery()
                    mainHandler.postDelayed({
                        try {
                            adapter.cancelDiscovery()
                            unregisterReceiver(receiver)
                        } catch (_: Exception) {}
                        result.success(found.values.toList())
                    }, 4500)
                }
                "connect" -> {
                    val address = call.argument<String>("address") ?: ""
                    val name = call.argument<String>("name") ?: "Thermal Printer"
                    val adapter = getAdapter()
                    if (adapter == null || address.isEmpty()) {
                        result.error("BT_UNAVAILABLE", "Bluetooth adapter or address missing.", null)
                        return@setMethodCallHandler
                    }
                    if (!hasBtPermissions()) {
                        requestBtPermissions()
                        result.error("PERMISSION_REQUIRED", "Grant Bluetooth permission first.", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            try { outputStream?.close() } catch (_: Exception) {}
                            try { socket?.close() } catch (_: Exception) {}
                            if (adapter.isDiscovering) adapter.cancelDiscovery()
                            val device = adapter.getRemoteDevice(address)
                            var sock: BluetoothSocket? = null
                            try {
                                sock = device.createRfcommSocketToServiceRecord(SPP_UUID)
                                sock.connect()
                            } catch (primaryErr: Exception) {
                                try { sock?.close() } catch (_: Exception) {}
                                val m = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                                sock = m.invoke(device, 1) as BluetoothSocket
                                sock.connect()
                            }
                            socket = sock
                            outputStream = sock.outputStream
                            connectedName = device.name ?: name
                            connectedAddress = address
                            mainHandler.post { result.success(true) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("CONNECT_FAILED", e.message ?: "Failed to connect printer", null) }
                        }
                    }.start()
                }
                "disconnect" -> {
                    try { outputStream?.close() } catch (_: Exception) {}
                    try { socket?.close() } catch (_: Exception) {}
                    outputStream = null
                    socket = null
                    connectedName = null
                    connectedAddress = null
                    result.success(true)
                }
                "printBytes" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val os = outputStream
                    if (bytes == null || os == null || socket?.isConnected != true) {
                        result.error("NOT_CONNECTED", "Bluetooth printer is not connected.", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            os.write(bytes)
                            os.flush()
                            mainHandler.post { result.success(true) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("PRINT_FAILED", e.message ?: "Print write failed", null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }
}
