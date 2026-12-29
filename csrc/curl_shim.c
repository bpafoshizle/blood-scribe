#include <curl/curl.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct {
    uint8_t *buf;
    size_t cap;
    size_t len;
    int truncated;
} bs_write_ctx;

static pthread_once_t g_curl_once = PTHREAD_ONCE_INIT;

static void bs_curl_init_impl(void) {
    curl_global_init(CURL_GLOBAL_DEFAULT);
}

void bs_curl_global_init(void) {
    pthread_once(&g_curl_once, bs_curl_init_impl);
}

static size_t bs_write_cb(char *ptr, size_t size, size_t nmemb, void *userdata) {
    bs_write_ctx *ctx = (bs_write_ctx *)userdata;
    size_t total = size * nmemb;
    if (total == 0) {
        return 0;
    }
    size_t avail = ctx->cap > ctx->len ? (ctx->cap - ctx->len) : 0;
    size_t to_copy = total < avail ? total : avail;
    if (to_copy > 0) {
        memcpy(ctx->buf + ctx->len, ptr, to_copy);
        ctx->len += to_copy;
    }
    if (to_copy < total) {
        ctx->truncated = 1;
    }
    return total;
}

/*
 * Performs an HTTP(S) multipart/form-data POST of an in-memory WAV buffer
 * to an OpenAI-compatible /v1/audio/transcriptions endpoint.
 *
 * Returns:
 *   0 on CURLE_OK (check *out_http_status for HTTP code, *out_truncated for truncation)
 *  >0 CURLcode on libcurl transport/timeout error
 *  -1 on invalid arguments or handle allocation failure
 */
int32_t bs_curl_post_wav(
    const char *url,
    const char *auth_header,
    const char *model,
    const char *language,
    const char *response_format,
    const uint8_t *wav_ptr,
    size_t wav_len,
    uint64_t connect_timeout_ms,
    uint64_t total_timeout_ms,
    uint8_t *out_ptr,
    size_t out_cap,
    uint64_t *out_len,
    int32_t *out_http_status,
    int32_t *out_truncated
) {
    if (!url || !model || !response_format || !wav_ptr || wav_len == 0 ||
        !out_ptr || !out_len || !out_http_status || !out_truncated) {
        return -1;
    }

    bs_curl_global_init();

    *out_len = 0;
    *out_http_status = 0;
    *out_truncated = 0;

    CURL *curl = curl_easy_init();
    if (!curl) {
        return -1;
    }

    struct curl_slist *headers = NULL;
    if (auth_header && auth_header[0] != '\0') {
        headers = curl_slist_append(headers, auth_header);
    }

    curl_mime *mime = curl_mime_init(curl);
    if (!mime) {
        if (headers) curl_slist_free_all(headers);
        curl_easy_cleanup(curl);
        return -1;
    }

    curl_mimepart *part = curl_mime_addpart(mime);
    curl_mime_name(part, "file");
    curl_mime_data(part, (const char *)wav_ptr, wav_len);
    curl_mime_filename(part, "utterance.wav");
    curl_mime_type(part, "audio/wav");

    part = curl_mime_addpart(mime);
    curl_mime_name(part, "model");
    curl_mime_data(part, model, CURL_ZERO_TERMINATED);

    part = curl_mime_addpart(mime);
    curl_mime_name(part, "temperature");
    curl_mime_data(part, "0", CURL_ZERO_TERMINATED);

    part = curl_mime_addpart(mime);
    curl_mime_name(part, "response_format");
    curl_mime_data(part, response_format, CURL_ZERO_TERMINATED);

    if (language && language[0] != '\0') {
        part = curl_mime_addpart(mime);
        curl_mime_name(part, "language");
        curl_mime_data(part, language, CURL_ZERO_TERMINATED);
    }

    bs_write_ctx ctx = {
        .buf = out_ptr,
        .cap = out_cap,
        .len = 0,
        .truncated = 0
    };

    curl_easy_setopt(curl, CURLOPT_URL, url);
    curl_easy_setopt(curl, CURLOPT_MIMEPOST, mime);
    if (headers) {
        curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
    }
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, bs_write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &ctx);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
    if (connect_timeout_ms > 0) {
        curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT_MS, (long)connect_timeout_ms);
    }
    if (total_timeout_ms > 0) {
        curl_easy_setopt(curl, CURLOPT_TIMEOUT_MS, (long)total_timeout_ms);
    }

    CURLcode res = curl_easy_perform(curl);
    long status = 0;
    if (res == CURLE_OK) {
        curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
    }

    *out_len = (uint64_t)ctx.len;
    *out_http_status = (int32_t)status;
    *out_truncated = ctx.truncated;

    curl_mime_free(mime);
    if (headers) {
        curl_slist_free_all(headers);
    }
    curl_easy_cleanup(curl);

    return (int32_t)res;
}
