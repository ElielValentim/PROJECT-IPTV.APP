package br.com.vnexustv.vnexus_tv

import android.Manifest
import android.app.ActivityManager
import android.app.UiModeManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.pm.PackageManager
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.speech.SpeechRecognizer
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        limparRecentesAntigos()
    }

    /**
     * App duplicado nos recentes (APP-05): até a 1.0.9 a atividade tinha afinidade vazia,
     * e o cartão criado por ela continua nos recentes depois de atualizar. Tira só os
     * cartões antigos desta mesma atividade; o atual fica. Na TV não faz nada.
     */
    private fun limparRecentesAntigos() {
        try {
            val modo = getSystemService(Context.UI_MODE_SERVICE) as UiModeManager
            if (modo.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION) return
            val gerenciador = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val tarefas = gerenciador.appTasks
            // Sem reconhecer a tarefa atual na lista, não apaga nada.
            if (tarefas.none { idDaTarefa(it) == taskId }) return
            for (tarefa in tarefas) {
                if (idDaTarefa(tarefa) == taskId) continue
                if (tarefa.taskInfo.baseIntent.component?.className != MainActivity::class.java.name) continue
                tarefa.finishAndRemoveTask()
            }
        } catch (_: Exception) {
            // Limpeza opcional: nunca impede o app de abrir.
        }
    }

    /** Antes do Android 10, `id` vem -1 numa tarefa parada; o `persistentId` é o que vale. */
    @Suppress("DEPRECATION")
    private fun idDaTarefa(tarefa: ActivityManager.AppTask): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tarefa.taskInfo.taskId
        else tarefa.taskInfo.persistentId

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
        // device_id estável (PROMPT K): ANDROID_ID, que sobrevive a reinstalar o app.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.com.vnexustv/aparelho")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "androidId" -> result.success(
                        try {
                            Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                        } catch (e: Exception) {
                            null
                        }
                    )
                    else -> result.notImplemented()
                }
            }
        // Microfone da busca: saber, sem pedir permissão, se o reconhecimento de voz
        // existe no aparelho e se a permissão foi negada de vez.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.com.vnexustv/voz")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "disponivel" -> result.success(
                        try {
                            SpeechRecognizer.isRecognitionAvailable(this)
                        } catch (e: Exception) {
                            false
                        }
                    )
                    "permitido" -> result.success(
                        checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                    )
                    // Só vale depois de já ter pedido: o sistema não mostra mais o pedido.
                    "negadaDeVez" -> result.success(
                        checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED &&
                            !shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)
                    )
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
