package com.example.dapurkita

import android.util.Log
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class RecipeTranslator(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dapurkita/recipe_translation")
    private val translators = mutableMapOf<Boolean, Translator>()
    private val downloads = mutableMapOf<Boolean, Task<Void>>()

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "translate") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val texts = call.argument<List<String>>("texts")
            if (texts.isNullOrEmpty()) {
                result.success(emptyList<String>())
                return@setMethodCallHandler
            }
            val toEnglish = call.argument<Boolean>("toEnglish") == true
            val translator = translators.getOrPut(toEnglish) {
                val source = if (toEnglish) TranslateLanguage.INDONESIAN else TranslateLanguage.ENGLISH
                val target = if (toEnglish) TranslateLanguage.ENGLISH else TranslateLanguage.INDONESIAN
                Translation.getClient(
                    TranslatorOptions.Builder().setSourceLanguage(source).setTargetLanguage(target).build()
                )
            }
            val ready = downloads.getOrPut(toEnglish) {
                translator.downloadModelIfNeeded(DownloadConditions.Builder().build())
            }
            ready.addOnSuccessListener {
                Tasks.whenAllSuccess<String>(texts.map(translator::translate))
                    .addOnSuccessListener { result.success(it) }
                    .addOnFailureListener {
                        Log.w("RecipeTranslator", "Recipe translation failed", it)
                        result.error("translation", it.message, null)
                    }
            }.addOnFailureListener {
                if (downloads[toEnglish] === ready) downloads.remove(toEnglish)
                Log.w("RecipeTranslator", "Language model download failed", it)
                result.error("translation_model", it.message, null)
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        translators.values.forEach(Translator::close)
    }
}
