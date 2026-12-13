package app.auralis.auralis

import android.content.Intent
import android.os.Bundle
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Anmeldung bei Google über die Play-Dienste (Kanal "auralis/auth").
 *
 * Die App bekommt nur einen kurzlebigen Zugangsschlüssel. Speichern muss sie
 * nichts: Die Play-Dienste verwalten die Freigabe selbst.
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null

    // Nur diese Berechtigung darf angefragt werden, egal was die Dart-Seite schickt.
    private val allowedScopes = setOf("https://www.googleapis.com/auth/youtube.readonly")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Schutz vor "Tapjacking": keine Tipps annehmen, wenn ein fremdes
        // Fenster darüber liegt.
        window.decorView.filterTouchesWhenObscured = true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "auralis/auth")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "authorize" -> authorize(call, result)
                    "clearToken" -> clearToken(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun authorize(call: MethodCall, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "Eine Anmeldung läuft bereits.", null)
            return
        }
        val scopes = (call.argument<List<String>>("scopes") ?: emptyList()).filter { it in allowedScopes }
        if (scopes.isEmpty()) {
            result.error("scope", "Keine erlaubte Berechtigung angefragt.", null)
            return
        }
        val interactive = call.argument<Boolean>("interactive") ?: false
        val request = AuthorizationRequest.builder()
            .setRequestedScopes(scopes.map { Scope(it) })
            .build()
        Identity.getAuthorizationClient(this).authorize(request)
            .addOnSuccessListener { auth ->
                val intent = auth.pendingIntent
                if (auth.hasResolution() && intent != null) {
                    if (!interactive) {
                        result.success(null)
                        return@addOnSuccessListener
                    }
                    pending = result
                    try {
                        startIntentSenderForResult(intent.intentSender, REQUEST_AUTH, null, 0, 0, 0, null)
                    } catch (e: Exception) {
                        pending = null
                        result.error("start", "Anmeldefenster liess sich nicht öffnen.", null)
                    }
                } else {
                    result.success(toMap(auth))
                }
            }
            .addOnFailureListener {
                // Keine Details weitergeben: Fehlermeldungen können interne Angaben enthalten.
                if (interactive) result.error("auth", "Anmeldung fehlgeschlagen.", null) else result.success(null)
            }
    }

    @Deprecated("Nötig für startIntentSenderForResult")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_AUTH) return
        val result = pending ?: return
        pending = null
        if (resultCode != RESULT_OK || data == null) {
            result.success(null)
            return
        }
        try {
            result.success(toMap(Identity.getAuthorizationClient(this).getAuthorizationResultFromIntent(data)))
        } catch (e: Exception) {
            result.error("auth", "Anmeldung fehlgeschlagen.", null)
        }
    }

    private fun clearToken(call: MethodCall, result: MethodChannel.Result) {
        val token = call.argument<String>("token")
        if (token.isNullOrEmpty()) {
            result.success(null)
            return
        }
        Identity.getAuthorizationClient(this)
            .clearToken(ClearTokenRequest.builder().setToken(token).build())
            .addOnCompleteListener { result.success(null) }
    }

    private fun toMap(auth: AuthorizationResult): Map<String, Any?> = mapOf(
        "accessToken" to auth.accessToken,
        "grantedScopes" to auth.grantedScopes,
    )

    companion object {
        private const val REQUEST_AUTH = 4711
    }
}
