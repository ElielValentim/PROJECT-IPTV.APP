package br.com.vnexustv.vnexus_tv

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Atualização do app pelo painel: abre o instalador do Android para o APK baixado.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.com.vnexustv/instalador")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "instalar" -> result.success(instalar(call.argument<String>("caminho")))
                    "abrirPermissao" -> {
                        abrirPermissao()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** `ok`, `permissao` (instalar apps desconhecidos desligado) ou `erro`. */
    private fun instalar(caminho: String?): String {
        if (caminho == null) return "erro"
        val arquivo = File(caminho)
        if (!arquivo.exists()) return "erro"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            return "permissao"
        }
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.instalador", arquivo)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "ok"
        } catch (e: Exception) {
            "erro"
        }
    }

    /** Tela do sistema "Instalar apps desconhecidos" deste app (ou a de segurança, em Android antigo / Fire OS 6). */
    private fun abrirPermissao() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
        } else {
            Intent(Settings.ACTION_SECURITY_SETTINGS)
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            try {
                startActivity(Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_: Exception) {
            }
        }
    }
}
