package com.example.hidden_cam

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.util.Collections
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.example.hidden_cam/hardware_scanner"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newCachedThreadPool()
    private val isActivityDestroyed = AtomicBoolean(false)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCameraCapabilities" -> result.success(getCameraCapabilities())
                    "getSensorCapabilities" -> result.success(getSensorCapabilities())
                    "scanLocalNetwork" -> {
                        ioExecutor.execute {
                            val response = performLocalNetworkScan()
                            mainHandler.post { result.success(response) }
                        }
                    }
                    "scanBluetoothDevices" -> performBluetoothScan(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun getCameraCapabilities(): Map<String, Any?> {
        return try {
            val cameraManager = getSystemService(Context.CAMERA_SERVICE) as? CameraManager
            if (cameraManager == null) {
                mapOf(
                    "hasCamera" to false,
                    "hasFlash" to false,
                    "hasFrontCamera" to false,
                    "hasMonochromeSensor" to false,
                    "cameraCount" to 0,
                )
            } else {
                val ids = cameraManager.cameraIdList
                var hasFlash = false
                var hasFront = false
                var hasMonochrome = false
                for (id in ids) {
                    val chars = cameraManager.getCameraCharacteristics(id)
                    if (chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true) {
                        hasFlash = true
                    }
                    if (chars.get(CameraCharacteristics.LENS_FACING) ==
                        CameraCharacteristics.LENS_FACING_FRONT
                    ) {
                        hasFront = true
                    }
                    val caps = chars.get(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES)
                    if (caps != null &&
                        caps.contains(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES_MONOCHROME)
                    ) {
                        hasMonochrome = true
                    }
                }
                mapOf(
                    "hasCamera" to ids.isNotEmpty(),
                    "hasFlash" to hasFlash,
                    "hasFrontCamera" to hasFront,
                    "hasMonochromeSensor" to hasMonochrome,
                    "cameraCount" to ids.size,
                )
            }
        } catch (e: Exception) {
            mapOf(
                "hasCamera" to false,
                "hasFlash" to false,
                "hasFrontCamera" to false,
                "hasMonochromeSensor" to false,
                "cameraCount" to 0,
                "error" to (e.message ?: "Camera query failed"),
            )
        }
    }

    private fun getSensorCapabilities(): Map<String, Any?> {
        return try {
            val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
            val mag = sensorManager?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
            mapOf(
                "hasMagnetometer" to (mag != null),
                "magnetometerName" to (mag?.name ?: "Unavailable"),
                "magnetometerVendor" to (mag?.vendor ?: ""),
            )
        } catch (e: Exception) {
            mapOf(
                "hasMagnetometer" to false,
                "error" to (e.message ?: "Sensor query failed"),
            )
        }
    }

    private fun isPortOpen(ip: String, port: Int, timeoutMs: Int = 110): Boolean {
        return try {
            Socket().use { socket ->
                socket.connect(InetSocketAddress(ip, port), timeoutMs)
                true
            }
        } catch (_: Exception) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    private fun performLocalNetworkScan(): Map<String, Any?> {
        val hasWifiFeature = packageManager.hasSystemFeature(PackageManager.FEATURE_WIFI)
        if (!hasWifiFeature) {
            return mapOf(
                "status" to "unsupported",
                "message" to "Wi-Fi hardware is not supported on this device.",
                "devices" to emptyList<Map<String, Any?>>(),
            )
        }

        val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        if (wifiManager == null || !wifiManager.isWifiEnabled) {
            return mapOf(
                "status" to "wifi_disabled",
                "message" to "Wi-Fi is turned off. Enable Wi-Fi to inspect the local network.",
                "devices" to emptyList<Map<String, Any?>>(),
            )
        }

        val connectivityManager =
            applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val activeNetwork = connectivityManager?.activeNetwork
        val capabilities = connectivityManager?.getNetworkCapabilities(activeNetwork)
        val isWifiConnected =
            capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true

        if (!isWifiConnected) {
            return mapOf(
                "status" to "wifi_disconnected",
                "message" to "Device is not connected to a Wi-Fi network.",
                "devices" to emptyList<Map<String, Any?>>(),
            )
        }

        val linkProps = connectivityManager?.getLinkProperties(activeNetwork)
        val localIp = linkProps?.linkAddresses
            ?.map { it.address }
            ?.filterIsInstance<Inet4Address>()
            ?.firstOrNull { !it.isLoopbackAddress }
            ?.hostAddress

        val gatewayIp = linkProps?.routes
            ?.firstOrNull { it.isDefaultRoute && it.gateway is Inet4Address }
            ?.gateway
            ?.hostAddress

        var frequencyMhz = 0
        var ssid = "Connected Wi-Fi"
        try {
            @Suppress("DEPRECATION")
            val info = wifiManager.connectionInfo
            if (info != null) {
                frequencyMhz = info.frequency
                val rawSsid = info.ssid?.replace("\"", "") ?: ""
                if (rawSsid.isNotEmpty() && rawSsid != "<unknown ssid>") {
                    ssid = rawSsid
                }
            }
        } catch (_: Exception) {
        }

        val discoveredDevices = ConcurrentHashMap<String, Map<String, Any?>>()

        // 1. Bounded mDNS (NSD) discovery with serialized resolution (Android only allows one resolveService at a time)
        val nsdManager = applicationContext.getSystemService(Context.NSD_SERVICE) as? NsdManager
        val serviceTypes = listOf("_http._tcp.", "_rtsp._tcp.", "_googlecast._tcp.", "_ipp._tcp.")
        val activeListeners = Collections.synchronizedList(mutableListOf<NsdManager.DiscoveryListener>())
        val resolveQueue = ConcurrentLinkedQueue<Pair<String, NsdServiceInfo>>()
        val isResolving = AtomicBoolean(false)
        val discoveryStopped = AtomicBoolean(false)

        fun processNextResolve() {
            if (nsdManager == null || discoveryStopped.get() || isActivityDestroyed.get()) return
            if (!isResolving.compareAndSet(false, true)) return
            val next = resolveQueue.poll()
            if (next == null) {
                isResolving.set(false)
                return
            }
            val (key, info) = next
            val isStreaming = info.serviceType.contains("rtsp", ignoreCase = true)
            @Suppress("DEPRECATION")
            try {
                nsdManager.resolveService(
                    info,
                    object : NsdManager.ResolveListener {
                        override fun onResolveFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
                            isResolving.set(false)
                            processNextResolve()
                        }

                        override fun onServiceResolved(resolved: NsdServiceInfo) {
                            @Suppress("DEPRECATION")
                            val resolvedHost = resolved.host?.hostAddress
                            val port = resolved.port
                            if (!resolvedHost.isNullOrBlank()) {
                                discoveredDevices[key] = mapOf(
                                    "name" to resolved.serviceName,
                                    "address" to if (port > 0) "$resolvedHost:$port" else resolvedHost,
                                    "type" to resolved.serviceType,
                                    "category" to if (isStreaming) "Streaming service (RTSP)" else "Local network service",
                                    "isStreamingService" to isStreaming,
                                )
                            }
                            isResolving.set(false)
                            processNextResolve()
                        }
                    },
                )
            } catch (_: Exception) {
                isResolving.set(false)
                processNextResolve()
            }
        }

        if (nsdManager != null) {
            for (serviceType in serviceTypes) {
                val listener = object : NsdManager.DiscoveryListener {
                    override fun onDiscoveryStarted(regType: String) {}
                    override fun onServiceFound(service: NsdServiceInfo) {
                        if (discoveryStopped.get()) return
                        val key = "nsd:${service.serviceName}:${service.serviceType}"
                        val isStreaming = service.serviceType.contains("rtsp", ignoreCase = true)
                        discoveredDevices.putIfAbsent(
                            key,
                            mapOf(
                                "name" to service.serviceName,
                                "address" to "mDNS local service",
                                "type" to service.serviceType,
                                "category" to if (isStreaming) "Streaming service (RTSP)" else "Local network service",
                                "isStreamingService" to isStreaming,
                            ),
                        )
                        resolveQueue.add(key to service)
                        processNextResolve()
                    }
                    override fun onServiceLost(service: NsdServiceInfo) {}
                    override fun onDiscoveryStopped(serviceType: String) {}
                    override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {}
                    override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
                }
                try {
                    nsdManager.discoverServices(serviceType, NsdManager.PROTOCOL_DNS_SD, listener)
                    activeListeners.add(listener)
                } catch (_: Exception) {
                }
            }
        }

        // 2. Bounded parallel /24 subnet reachability + RTSP/HTTP port check (.1..254)
        val probePool = Executors.newFixedThreadPool(64)
        val targets = linkedSetOf<String>()
        if (gatewayIp != null) targets.add(gatewayIp)
        if (localIp != null) {
            val parts = localIp.split(".")
            if (parts.size == 4) {
                val prefix = "${parts[0]}.${parts[1]}.${parts[2]}"
                for (host in 1..254) {
                    targets.add("$prefix.$host")
                }
                targets.remove(localIp)
            }
        }

        if (targets.isNotEmpty()) {
            val latch = CountDownLatch(targets.size)
            for (ip in targets) {
                probePool.execute {
                    try {
                        val reachable = InetAddress.getByName(ip).isReachable(90)
                        val hasRtsp = isPortOpen(ip, 554, 80) ||
                            isPortOpen(ip, 8554, 80) ||
                            isPortOpen(ip, 10554, 70)
                        val hasWeb = if (!reachable && !hasRtsp) {
                            isPortOpen(ip, 80, 75) ||
                                isPortOpen(ip, 8080, 75) ||
                                isPortOpen(ip, 8000, 70) ||
                                isPortOpen(ip, 8888, 70)
                        } else {
                            false
                        }

                        if (reachable || hasRtsp || hasWeb) {
                            val label = when {
                                ip == gatewayIp -> "Local Gateway / Router"
                                hasRtsp -> "Network Media / RTSP Host"
                                else -> "Active Local Host"
                            }
                            val category = when {
                                ip == gatewayIp -> "Router / Gateway"
                                hasRtsp -> "Streaming service (RTSP)"
                                else -> "Local device"
                            }
                            discoveredDevices.putIfAbsent(
                                "ip:$ip",
                                mapOf(
                                    "name" to label,
                                    "address" to ip,
                                    "type" to if (hasRtsp) "RTSP port open" else "LAN host",
                                    "category" to category,
                                    "isStreamingService" to hasRtsp,
                                ),
                            )
                        }
                    } catch (_: Exception) {
                    } finally {
                        latch.countDown()
                    }
                }
            }
            latch.await(5500, TimeUnit.MILLISECONDS)
        } else {
            Thread.sleep(1600)
        }
        probePool.shutdownNow()
        discoveryStopped.set(true)

        if (nsdManager != null) {
            for (listener in activeListeners) {
                try {
                    nsdManager.stopServiceDiscovery(listener)
                } catch (_: Exception) {
                }
            }
        }

        val sortedDevices = discoveredDevices.values.sortedWith(
            compareByDescending<Map<String, Any?>> { it["isStreamingService"] == true }
                .thenByDescending { (it["category"] as? String)?.contains("Gateway") == true }
                .thenBy { (it["address"] as? String) ?: "" }
        )

        val bandLabel = when {
            frequencyMhz >= 4900 -> "5.0 GHz"
            frequencyMhz >= 2400 -> "2.4 GHz"
            else -> "Wi-Fi Connected"
        }

        return mapOf(
            "status" to "ok",
            "ssid" to ssid,
            "localIp" to (localIp ?: "Unavailable"),
            "gatewayIp" to (gatewayIp ?: "Unavailable"),
            "frequencyMhz" to frequencyMhz,
            "bandLabel" to bandLabel,
            "deviceCount" to sortedDevices.size,
            "message" to if (sortedDevices.isEmpty()) "Wi-Fi connected, but no LAN hosts/services responded to the current probes. Client isolation, firewall rules, or sleeping devices can cause this." else "Local network discovery completed.",
            "devices" to sortedDevices,
        )
    }

    @SuppressLint("MissingPermission")
    private fun performBluetoothScan(methodResult: MethodChannel.Result) {
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) {
            methodResult.success(
                mapOf(
                    "status" to "unsupported",
                    "message" to "Bluetooth Low Energy (BLE) is not supported on this device.",
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        val btManager = applicationContext.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter: BluetoothAdapter? = btManager?.adapter
        if (adapter == null) {
            methodResult.success(
                mapOf(
                    "status" to "unsupported",
                    "message" to "Bluetooth adapter is unavailable.",
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        if (!adapter.isEnabled) {
            methodResult.success(
                mapOf(
                    "status" to "bluetooth_disabled",
                    "message" to "Bluetooth is turned off. Enable Bluetooth to scan nearby BLE beacons.",
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        val hasPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        }

        if (!hasPermission) {
            methodResult.success(
                mapOf(
                    "status" to "permission_denied",
                    "message" to "Bluetooth scan permission was denied.",
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        val scanner = adapter.bluetoothLeScanner
        if (scanner == null) {
            methodResult.success(
                mapOf(
                    "status" to "unsupported",
                    "message" to "BLE scanner is unavailable on this device.",
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        val foundDevices = ConcurrentHashMap<String, Map<String, Any?>>()
        val canReadNames = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        val scanFailureCode = java.util.concurrent.atomic.AtomicInteger(-1)
        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                val device = result.device ?: return
                val addr = device.address ?: return
                val maskedAddr = if (addr.length >= 5) "••:••:${addr.takeLast(5)}" else addr
                val rawName = if (canReadNames) {
                    try {
                        device.name
                    } catch (_: SecurityException) {
                        null
                    }
                } else {
                    null
                }
                val displayName = rawName?.takeIf { it.isNotBlank() }
                    ?: result.scanRecord?.deviceName?.takeIf { it.isNotBlank() }
                    ?: "Nearby BLE Device"

                foundDevices[addr] = mapOf(
                    "name" to displayName,
                    "address" to maskedAddr,
                    "rssi" to result.rssi,
                    "category" to "Bluetooth Low Energy beacon",
                )
            }

            override fun onScanFailed(errorCode: Int) {
                scanFailureCode.set(errorCode)
            }
        }

        try {
            scanner.startScan(callback)
        } catch (se: SecurityException) {
            methodResult.success(
                mapOf(
                    "status" to "permission_denied",
                    "message" to (se.message ?: "Bluetooth permission denied."),
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        } catch (e: Exception) {
            methodResult.success(
                mapOf(
                    "status" to "failed",
                    "message" to (e.message ?: "Failed to start BLE scan."),
                    "devices" to emptyList<Map<String, Any?>>(),
                ),
            )
            return
        }

        mainHandler.postDelayed({
            try {
                scanner.stopScan(callback)
            } catch (_: Exception) {
            }
            if (isActivityDestroyed.get()) return@postDelayed
            val sortedBle = foundDevices.values.sortedByDescending {
                (it["rssi"] as? Int) ?: -120
            }
            methodResult.success(
                mapOf(
                    "status" to if (scanFailureCode.get() >= 0) "scan_failed" else "ok",
                    "message" to if (scanFailureCode.get() >= 0) "BLE scan failed with Android error code ${scanFailureCode.get()}." else if (sortedBle.isEmpty()) "BLE scan completed; no advertising devices were observed during this scan." else "BLE scan completed.",
                    "deviceCount" to sortedBle.size,
                    "devices" to sortedBle,
                ),
            )
        }, 6000L)
    }

    override fun onDestroy() {
        isActivityDestroyed.set(true)
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
