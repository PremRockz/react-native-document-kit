package com.documentkit

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

/**
 * filesDir/document-kit/saved/<folder>/<file name>
 *
 * Files the app keeps for good (note photos, attachments), unlike everything
 * else DocumentKit writes, which lives in cacheDir and can be cleared by the OS.
 * Callers address files by their path relative to this folder.
 */
internal object DocumentKitSavedFiles {
  private const val ROOT_DIRECTORY = "document-kit/saved"
  private const val PART_SUFFIX = ".part"
  private const val MAX_NAME_ATTEMPTS = 1000

  fun root(context: Context): File = File(context.filesDir, ROOT_DIRECTORY)

  /** Ends in "/" so a relative path can be appended. */
  fun rootUri(context: Context): String = Uri.fromFile(root(context)).toString().trimEnd('/') + "/"

  /** Copies [sourceUri] (file:// or content://) into [folder] and returns the kept file. */
  @Throws(IOException::class)
  fun save(context: Context, sourceUri: Uri, fileName: String, folder: String): File {
    val root = root(context)
    val directory = resolveInside(root, sanitizeFolder(folder))
    if (!directory.isDirectory && !directory.mkdirs()) {
      throw IOException("Could not create ${directory.path}")
    }
    val name = sanitizeFileName(fileName.ifBlank { sourceName(context, sourceUri) })
    val target = freeFile(directory, name)
    // Written under a temporary name first, so a failed copy never leaves a half file behind.
    val partFile = File(directory, "${target.name}$PART_SUFFIX")
    try {
      val input = context.contentResolver.openInputStream(sourceUri)
        ?: throw IOException("Could not open $sourceUri")
      input.use { source -> FileOutputStream(partFile).use { source.copyTo(it) } }
      if (!partFile.renameTo(target)) {
        throw IOException("Could not finish ${target.name}")
      }
    } catch (error: IOException) {
      partFile.delete()
      throw error
    }
    return target
  }

  fun relativePath(context: Context, file: File): String =
    file.canonicalFile.relativeTo(root(context).canonicalFile).invariantSeparatorsPath

  /** False when there was no file at [path]. */
  @Throws(IOException::class)
  fun delete(context: Context, path: String): Boolean {
    val root = root(context)
    val file = resolveInside(root, path)
    if (file == root.canonicalFile) {
      throw IOException("Use clearSavedFiles to delete every saved file")
    }
    if (!file.exists()) {
      return false
    }
    if (!file.deleteRecursively()) {
      throw IOException("Could not delete $path")
    }
    return true
  }

  @Throws(IOException::class)
  fun clear(context: Context, folder: String) {
    val directory = resolveInside(root(context), sanitizeFolder(folder))
    if (directory.exists() && !directory.deleteRecursively()) {
      throw IOException("Could not clear $folder")
    }
  }

  /** [relativePath] inside [root], refusing anything (like "../") that would leave it. */
  @Throws(IOException::class)
  private fun resolveInside(root: File, relativePath: String): File {
    val rootCanonical = root.canonicalFile
    val resolved = File(rootCanonical, relativePath).canonicalFile
    if (resolved != rootCanonical && !resolved.path.startsWith(rootCanonical.path + File.separator)) {
      throw IOException("$relativePath is outside the saved-files folder")
    }
    return resolved
  }

  private fun sanitizeFolder(folder: String): String =
    folder.split('/', '\\')
      .map { it.trim() }
      .filter { it.isNotEmpty() && it != "." && it != ".." }
      .joinToString("/") { sanitizeFileName(it) }

  /** No spaces or path characters, so the file:// URI needs no escaping. */
  private fun sanitizeFileName(fileName: String): String {
    val cleaned = fileName.trim().replace(Regex("[\\s/\\\\:*?\"<>|]+"), "_").trimStart('.')
    return cleaned.ifEmpty { "File_${System.currentTimeMillis()}" }
  }

  /** [name], or name-2.ext, name-3.ext… when it is taken. */
  @Throws(IOException::class)
  private fun freeFile(directory: File, name: String): File {
    val candidate = File(directory, name)
    if (!candidate.exists()) {
      return candidate
    }
    val baseName = candidate.nameWithoutExtension
    val extension = candidate.extension.let { if (it.isEmpty()) "" else ".$it" }
    for (number in 2..MAX_NAME_ATTEMPTS) {
      val numbered = File(directory, "$baseName-$number$extension")
      if (!numbered.exists()) {
        return numbered
      }
    }
    throw IOException("No free name for $name")
  }

  private fun sourceName(context: Context, uri: Uri): String {
    if (uri.scheme == "content") {
      context.contentResolver
        .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
        ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        ?.let { return it }
    }
    return uri.lastPathSegment?.substringAfterLast('/').orEmpty()
  }
}
