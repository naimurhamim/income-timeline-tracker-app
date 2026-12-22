package com.naim.money_tracker

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val APK_UPDATER_CHANNEL = "com.naim.money_tracker/apk_updater"
        private const val APP_ICON_CHANNEL = "com.naim.money_tracker/app_icon"
        private val LAUNCHER_ALIASES = listOf(
            "LauncherForest",
            "LauncherMonochrome",
            "LauncherGold"
        )
    }

    private fun componentForAlias(alias: String): ComponentName {
        return ComponentName(applicationContext, "${packageName}.$alias")
    }

    private fun getActiveLauncherAlias(): String {
        for (alias in LAUNCHER_ALIASES) {
            val state = packageManager.getComponentEnabledSetting(componentForAlias(alias))
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return alias
            }
        }
        return "LauncherForest"
    }

    private fun setLauncherAlias(targetAlias: String): Boolean {
        if (!LAUNCHER_ALIASES.contains(targetAlias)) {
            return false
        }
        val pm = packageManager
        val targetComponent = componentForAlias(targetAlias)
        val targetState = pm.getComponentEnabledSetting(targetComponent)
        val othersAlreadyDisabled = LAUNCHER_ALIASES
            .filter { it != targetAlias }
            .all {
                pm.getComponentEnabledSetting(componentForAlias(it)) ==
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            }

        val targetAlreadyActive = if (targetAlias == "LauncherForest") {
            targetState == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                targetState == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
        } else {
            targetState == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        }

        if (targetAlreadyActive && othersAlreadyDisabled) {
            return true
        }

        // Enable target component BEFORE disabling peers so Android always
        // keeps at least one active MAIN/LAUNCHER entry point.
        if (targetState != PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
            pm.setComponentEnabledSetting(
                targetComponent,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP
            )
        }

        for (alias in LAUNCHER_ALIASES) {
            if (alias == targetAlias) continue
            val component = componentForAlias(alias)
            if (pm.getComponentEnabledSetting(component) !=
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            ) {
                pm.setComponentEnabledSetting(
                    component,
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
        }
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_ICON_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setLauncherAlias" -> {
                    val alias = call.argument<String>("alias")
                    if (alias.isNullOrBlank() || !LAUNCHER_ALIASES.contains(alias)) {
                        result.error(
                            "INVALID_ALIAS",
                            "Unsupported launcher alias: $alias",
                            null
                        )
                    } else {
                        try {
                            result.success(setLauncherAlias(alias))
                        } catch (e: Exception) {
                            result.error("ICON_SWITCH_FAILED", e.message, null)
                        }
                    }
                }
                "getActiveLauncherAlias" -> {
                    try {
                        result.success(getActiveLauncherAlias())
                    } catch (e: Exception) {
                        result.error("ICON_QUERY_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APK_UPDATER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSupportedAbis" -> {
                    result.success(Build.SUPPORTED_ABIS.toList())
                }

                "canRequestPackageInstalls" -> {
                    val canInstall = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        packageManager.canRequestPackageInstalls()
                    result.success(canInstall)
                }

                "openInstallPermissionSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(settingsIntent)
                    }
                    result.success(true)
                }

                "installApk" -> {
                    val apkPath = call.argument<String>("path")
                    if (apkPath.isNullOrBlank()) {
                        result.error("MISSING_APK", "APK path is required", null)
                        return@setMethodCallHandler
                    }
                    val apkFile = File(apkPath)
                    if (!apkFile.exists() || apkFile.length() == 0L) {
                        result.error("MISSING_APK", "Downloaded APK file does not exist", null)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        result.success("needs_permission")
                        return@setMethodCallHandler
                    }
                    try {
                        val contentUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.apk_installer_provider",
                            apkFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(contentUri, "application/vnd.android.package-archive")
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK
                            )
                        }
                        startActivity(installIntent)
                        result.success("launched")
                    } catch (e: Exception) {
                        result.error("INSTALL_FAILED", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}

