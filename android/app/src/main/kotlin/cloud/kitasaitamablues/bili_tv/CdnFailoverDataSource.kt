package cloud.kitasaitamablues.bili_tv

import android.net.Uri
import android.util.Log
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.HttpDataSource
import androidx.media3.datasource.TransferListener
import java.io.IOException

/**
 * Reopens the same media byte range on the next CDN candidate when an HTTP
 * connection fails during open or read.
 */
@UnstableApi
class CdnFailoverDataSource private constructor(
    private val candidateUris: List<Uri>,
    private val httpDataSourceFactory: HttpDataSource.Factory,
    private val trackType: String
) : DataSource {

    companion object {
        private const val TAG = "TvMedia3Player"
        private const val MIN_PROGRESS_BYTES_FOR_WRAP_RETRY = 512L * 1024L
        private const val MAX_WRAP_RETRIES = 2
    }

    private val transferListeners = mutableListOf<TransferListener>()

    private var currentDataSource: HttpDataSource? = null
    private var originalDataSpec: DataSpec? = null
    private var currentUri: Uri? = null
    private var currentCandidateIndex: Int = -1
    private var bytesReadSinceOpen: Long = 0L
    private var bytesReadSinceLastFailover: Long = 0L
    private var wrapRetries: Int = 0

    override fun addTransferListener(transferListener: TransferListener) {
        if (!transferListeners.contains(transferListener)) {
            transferListeners.add(transferListener)
        }
    }

    override fun open(dataSpec: DataSpec): Long {
        closeCurrent()
        originalDataSpec = dataSpec
        bytesReadSinceOpen = 0L
        bytesReadSinceLastFailover = 0L
        wrapRetries = 0

        // For multi-URI sources (such as HLS playlists loading .m4s/.ts segments),
        // pass sub-requests through with their exact requested URI untouched.
        if (candidateUris.isEmpty() || dataSpec.uri != candidateUris.first()) {
            currentCandidateIndex = -1
            val source = httpDataSourceFactory.createDataSource()
            transferListeners.forEach(source::addTransferListener)
            try {
                val length = source.open(dataSpec)
                currentDataSource = source
                currentUri = dataSpec.uri
                return length
            } catch (error: IOException) {
                closeQuietly(source)
                throw error
            }
        }

        currentCandidateIndex = 0

        var lastError: IOException? = null
        while (currentCandidateIndex < candidateUris.size) {
            try {
                return openCurrentCandidate(dataSpec.position)
            } catch (error: IOException) {
                lastError = error
                logFailure("open", error)
                currentCandidateIndex++
            }
        }
        throw lastError ?: IOException("No CDN candidates available for $trackType")
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0

        while (true) {
            val source = currentDataSource
                ?: throw IOException("$trackType data source is not open")
            try {
                val readCount = source.read(buffer, offset, length)
                if (readCount > 0) {
                    bytesReadSinceOpen += readCount
                    bytesReadSinceLastFailover += readCount
                }
                return readCount
            } catch (error: IOException) {
                logFailure("read", error)
                if (!openNextCandidateAfterFailure()) {
                    throw error
                }
            }
        }
    }

    override fun getUri(): Uri? = currentUri

    override fun close() {
        closeCurrent()
        originalDataSpec = null
        bytesReadSinceOpen = 0L
        bytesReadSinceLastFailover = 0L
        wrapRetries = 0
        currentCandidateIndex = -1
    }

    private fun openNextCandidateAfterFailure(): Boolean {
        if (currentCandidateIndex < 0) return false
        closeCurrent()
        val basePosition = originalDataSpec?.position ?: 0L
        val resumePosition = basePosition + bytesReadSinceOpen
        val hadSubstantialProgress = bytesReadSinceLastFailover >= MIN_PROGRESS_BYTES_FOR_WRAP_RETRY
        bytesReadSinceLastFailover = 0L

        while (++currentCandidateIndex < candidateUris.size) {
            try {
                openCurrentCandidate(resumePosition)
                return true
            } catch (error: IOException) {
                logFailure("open", error)
            }
        }

        // 若此前已持续流畅读取超过 512KB 后遭遇长连接尾部断流，允许绕回候选池通过 HTTP Range 续传
        if (hadSubstantialProgress && wrapRetries < MAX_WRAP_RETRIES && candidateUris.isNotEmpty()) {
            wrapRetries++
            currentCandidateIndex = 0
            while (currentCandidateIndex < candidateUris.size) {
                try {
                    openCurrentCandidate(resumePosition)
                    return true
                } catch (error: IOException) {
                    logFailure("open-wrap", error)
                    currentCandidateIndex++
                }
            }
        }
        return false
    }

    private fun openCurrentCandidate(position: Long): Long {
        val baseSpec = originalDataSpec
            ?: throw IOException("$trackType data source has no request")
        val candidateUri = candidateUris[currentCandidateIndex]
        val candidateSpec = baseSpec.buildUpon()
            .setUri(candidateUri)
            .setUriPositionOffset(0L)
            .setPosition(position)
            .build()
        val source = httpDataSourceFactory.createDataSource()

        transferListeners.forEach(source::addTransferListener)
        try {
            val length = source.open(candidateSpec)
            currentDataSource = source
            currentUri = candidateUri
            return length
        } catch (error: IOException) {
            closeQuietly(source)
            throw error
        }
    }

    private fun logFailure(stage: String, error: IOException) {
        val failedIndex = currentCandidateIndex.coerceAtLeast(0)
        val failedHost = candidateUris.getOrNull(failedIndex)?.host ?: "unknown"
        val nextHost = candidateUris.getOrNull(failedIndex + 1)?.host
        Log.w(
            TAG,
            "diag cdn-failover track=$trackType stage=$stage host=$failedHost " +
                "next=${nextHost ?: "none"} resumeOffset=$bytesReadSinceOpen",
            error
        )
    }

    private fun closeCurrent() {
        currentDataSource?.let(::closeQuietly)
        currentDataSource = null
        currentUri = null
    }

    private fun closeQuietly(source: HttpDataSource) {
        try {
            source.close()
        } catch (_: Exception) {
        }
    }

    /** Creates one failover data source per Media3 loader. */
    class Factory(
        candidateUrls: List<String>,
        private val httpDataSourceFactory: HttpDataSource.Factory,
        private val trackType: String
    ) : DataSource.Factory {
        private val candidateUris: List<Uri> = candidateUrls
            .asSequence()
            .filter { it.isNotBlank() }
            .map(Uri::parse)
            .filter { it.host?.isNotBlank() == true }
            .distinctBy(Uri::toString)
            .toList()

        init {
            require(candidateUris.isNotEmpty()) {
                "At least one CDN candidate is required for $trackType"
            }
        }

        override fun createDataSource(): DataSource =
            CdnFailoverDataSource(
                candidateUris = candidateUris,
                httpDataSourceFactory = httpDataSourceFactory,
                trackType = trackType
            )
    }
}
