package br.com.vnexustv.vnexus_tv

import androidx.core.content.FileProvider

/** Subclasse própria para não colidir com o FileProvider de outros plugins no manifesto. */
class InstaladorFileProvider : FileProvider()
