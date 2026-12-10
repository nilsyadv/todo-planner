package id.personal.to_do_planner

import android.accounts.Account
import android.accounts.AccountManager
import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.gms.auth.GoogleAuthUtil
import com.google.android.gms.auth.UserRecoverableAuthException
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Extends FlutterFragmentActivity because the biometric prompt
 * (local_auth) needs a FragmentActivity. Besides hosting Flutter this does two native things:
 *
 * 1. Switches the launcher icon: the manifest has one `Icon_<theme>`
 *    activity-alias per color theme, and exactly one is enabled.
 * 2. Shows Android's own Google-account picker (`planner/accounts`), which
 *    needs no Google Cloud setup, and returns the chosen account's email.
 *    It can also ask Google Play services for an access token for that account
 *    (`googleAccessToken`) so the app can read the profile (name, photo).
 */
class MainActivity : FlutterFragmentActivity() {
    private var pendingAccount: MethodChannel.Result? = null

    // A token request waiting for the person to approve the access screen.
    private var pendingToken: MethodChannel.Result? = null
    private var tokenAccount: String? = null
    private var tokenScope: String? = null
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        FocusBlockBridge.register(messenger, applicationContext)

        MethodChannel(messenger, "planner/app_icon")
            .setMethodCallHandler { call, result ->
                if (call.method != "set") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val ids = call.argument<List<String>>("ids") ?: emptyList()
                val selected = call.argument<String>("id")
                if (selected == null || !ids.contains(selected)) {
                    result.error("bad_args", "unknown icon id", null)
                    return@setMethodCallHandler
                }
                try {
                    val pm = packageManager
                    // Enable the new one first so there is always a launcher entry.
                    val order = ids.sortedBy { it != selected }
                    for (id in order) {
                        val component = ComponentName(this, "$packageName.Icon_$id")
                        val state = if (id == selected)
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        else
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        if (pm.getComponentEnabledSetting(component) != state) {
                            pm.setComponentEnabledSetting(
                                component, state, PackageManager.DONT_KILL_APP
                            )
                        }
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }

        MethodChannel(messenger, "planner/accounts")
            .setMethodCallHandler { call, result ->
                if (call.method == "googleAccessToken") {
                    val name = call.argument<String>("account")
                    val scopes = call.argument<List<String>>("scopes") ?: emptyList()
                    if (name == null || scopes.isEmpty()) {
                        result.error("bad_args", "account and scopes are required", null)
                    } else {
                        fetchToken(name, "oauth2:" + scopes.joinToString(" "), result)
                    }
                    return@setMethodCallHandler
                }
                if (call.method == "clearGoogleToken") {
                    val token = call.argument<String>("token")
                    Thread {
                        try {
                            if (token != null) GoogleAuthUtil.clearToken(this, token)
                        } catch (_: Exception) {
                        }
                        main.post { result.success(null) }
                    }.start()
                    return@setMethodCallHandler
                }
                if (call.method != "pickGoogleAccount") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingAccount != null) {
                    result.error("busy", "The account picker is already open.", null)
                    return@setMethodCallHandler
                }
                pendingAccount = result
                try {
                    val types = arrayOf("com.google")
                    val intent: Intent = if (Build.VERSION.SDK_INT >= 26) {
                        AccountManager.newChooseAccountIntent(
                            null, null, types, null, null, null, null
                        )
                    } else {
                        @Suppress("DEPRECATION")
                        AccountManager.newChooseAccountIntent(
                            null, null, types, false, null, null, null, null
                        )
                    }
                    startActivityForResult(intent, PICK_ACCOUNT)
                } catch (e: Exception) {
                    pendingAccount = null
                    result.error("failed", e.message, null)
                }
            }
    }

    /**
     * Asks Google Play services for an access token. If Google wants the person
     * to approve access first, its screen is shown and the request is retried.
     */
    private fun fetchToken(name: String, scope: String, result: MethodChannel.Result) {
        if (pendingToken != null) {
            result.error("busy", "Another sign-in step is running.", null)
            return
        }
        Thread {
            try {
                val token = GoogleAuthUtil.getToken(this, Account(name, "com.google"), scope)
                main.post { result.success(token) }
            } catch (e: UserRecoverableAuthException) {
                main.post {
                    pendingToken = result
                    tokenAccount = name
                    tokenScope = scope
                    try {
                        startActivityForResult(e.intent!!, CONSENT)
                    } catch (x: Exception) {
                        pendingToken = null
                        result.error("consent_failed", x.message, null)
                    }
                }
            } catch (e: Exception) {
                main.post { result.error("token_failed", e.javaClass.simpleName + ": " + e.message, null) }
            }
        }.start()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PICK_ACCOUNT) {
            val reply = pendingAccount
            pendingAccount = null
            // Null = the person cancelled.
            reply?.success(
                if (resultCode == Activity.RESULT_OK)
                    data?.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
                else null
            )
            return
        }
        if (requestCode == CONSENT) {
            val reply = pendingToken
            val name = tokenAccount
            val scope = tokenScope
            pendingToken = null
            if (reply == null || name == null || scope == null) return
            if (resultCode != Activity.RESULT_OK) {
                reply.error("consent_denied", "Access was not approved.", null)
                return
            }
            // Approved: ask again, now it succeeds.
            Thread {
                try {
                    val token = GoogleAuthUtil.getToken(this, Account(name, "com.google"), scope)
                    main.post { reply.success(token) }
                } catch (e: Exception) {
                    main.post { reply.error("token_failed", e.javaClass.simpleName + ": " + e.message, null) }
                }
            }.start()
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    private companion object {
        const val PICK_ACCOUNT = 7421
        const val CONSENT = 7422
    }
}
