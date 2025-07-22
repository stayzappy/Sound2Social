#include <jni.h>
#include <string>
#include <opus/opus.h>
#include <ogg/ogg.h>
#include <android/log.h>
#include <cstdlib>
#include <ctime>

#define LOG_TAG "OggOpusJNI"
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

static OpusEncoder* encoder = nullptr;
static FILE* outputFile = nullptr;
static ogg_stream_state oggStream;
static int packetCount = 0;
static int sampleRateGlobal = 0;
static int channelsGlobal = 0;
static ogg_int64_t totalSamples = 0;

static bool write_ogg_page() {
    ogg_page page;
    int result = ogg_stream_flush(&oggStream, &page);
    if (result > 0) {
        fwrite(page.header, 1, page.header_len, outputFile);
        fwrite(page.body, 1, page.body_len, outputFile);
        return true;
    }
    return false;
}

static void write_ogg_page_force() {
    ogg_page page;
    while (ogg_stream_flush(&oggStream, &page)) {
        fwrite(page.header, 1, page.header_len, outputFile);
        fwrite(page.body, 1, page.body_len, outputFile);
    }
}

static void write_opus_header() {
    // OpusHead header per RFC 7845
    unsigned char header[19];
    memcpy(header, "OpusHead", 8);  // Magic signature
    header[8] = 1;                  // Version
    header[9] = channelsGlobal;     // Channel count
    header[10] = 0; header[11] = 0; // Pre-skip (little endian)
    header[12] = 0; header[13] = 0;
    header[14] = (sampleRateGlobal & 0xff);       // Input sample rate (little endian)
    header[15] = (sampleRateGlobal >> 8) & 0xff;
    header[16] = (sampleRateGlobal >> 16) & 0xff;
    header[17] = (sampleRateGlobal >> 24) & 0xff;
    header[18] = 0;                 // Output gain (0)
    
    ogg_packet packet;
    packet.packet = header;
    packet.bytes = sizeof(header);
    packet.b_o_s = 1;  // beginning of stream
    packet.e_o_s = 0;
    packet.granulepos = 0;
    packet.packetno = 0;
    
    ogg_stream_packetin(&oggStream, &packet);
    write_ogg_page();
}

static void write_opus_tags() {
    // Minimal OpusTags header with vendor string
    const char* vendor = "Encoded with libopus + libogg";
    int vendor_len = (int)strlen(vendor);
    
    int size = 8 + 4 + vendor_len + 4; // "OpusTags" + vendor_len + vendor + user_comment_list_length (0)
    unsigned char* tags = new unsigned char[size];
    unsigned char* p = tags;
    
    memcpy(p, "OpusTags", 8);
    p += 8;
    // Vendor string length (little endian)
    p[0] = vendor_len & 0xFF;
    p[1] = (vendor_len >> 8) & 0xFF;
    p[2] = (vendor_len >> 16) & 0xFF;
    p[3] = (vendor_len >> 24) & 0xFF;
    p += 4;
    memcpy(p, vendor, vendor_len);
    p += vendor_len;
    // User comment list length (0)
    p[0] = 0; p[1] = 0; p[2] = 0; p[3] = 0;
    
    ogg_packet packet;
    packet.packet = tags;
    packet.bytes = size;
    packet.b_o_s = 0;
    packet.e_o_s = 0;
    packet.granulepos = 0;
    packet.packetno = 1;
    
    ogg_stream_packetin(&oggStream, &packet);
    write_ogg_page();
    
    delete[] tags;
}

extern "C"
JNIEXPORT jint JNICALL
Java_com_zappy_sound2social_InternalAudioCaptureService_00024Companion_nativeStartEncoder(
        JNIEnv* env, jobject /* this */, jstring path, jint sampleRate, jint channels) {
    const char* outPath = env->GetStringUTFChars(path, 0);
    int err;

    encoder = opus_encoder_create(sampleRate, channels, OPUS_APPLICATION_AUDIO, &err);
    if (err != OPUS_OK) {
        LOGE("Failed to create encoder: %s", opus_strerror(err));
        env->ReleaseStringUTFChars(path, outPath);
        return -1;
    }

    outputFile = fopen(outPath, "wb");
    if (!outputFile) {
        LOGE("Failed to open output file");
        opus_encoder_destroy(encoder);
        encoder = nullptr;
        env->ReleaseStringUTFChars(path, outPath);
        return -1;
    }

    sampleRateGlobal = sampleRate;
    channelsGlobal = channels;

    srand((unsigned)time(nullptr));
    int serial = rand();
    ogg_stream_init(&oggStream, serial);
    packetCount = 0;
    totalSamples = 0;

    write_opus_header();
    write_opus_tags();

    LOGE("Encoder started at path: %s", outPath);
    env->ReleaseStringUTFChars(path, outPath);
    return 0;
}

extern "C"
JNIEXPORT jint JNICALL
Java_com_zappy_sound2social_InternalAudioCaptureService_00024Companion_nativeEncode(
        JNIEnv* env, jobject /* this */, jbyteArray buffer, jint length) {
    if (!encoder || !outputFile) return -1;

    jbyte* input = env->GetByteArrayElements(buffer, nullptr);

    // Calculate frame size in samples per channel (16-bit PCM)
    int frameSize = length / (2 * channelsGlobal);

    unsigned char encoded[4000];
    int nbBytes = opus_encode(encoder, (const opus_int16*)input, frameSize, encoded, sizeof(encoded));
    if (nbBytes < 0) {
        LOGE("Encoding failed: %s", opus_strerror(nbBytes));
        env->ReleaseByteArrayElements(buffer, input, JNI_ABORT);
        return -1;
    }

    totalSamples += frameSize;

    ogg_packet packet;
    packet.packet = encoded;
    packet.bytes = nbBytes;
    packet.b_o_s = 0;
    packet.e_o_s = 0;
    packet.granulepos = totalSamples;
    packet.packetno = packetCount + 2;

    ogg_stream_packetin(&oggStream, &packet);
    while (write_ogg_page());

    packetCount++;

    env->ReleaseByteArrayElements(buffer, input, JNI_ABORT);
    return nbBytes;
}

extern "C"
JNIEXPORT jint JNICALL
Java_com_zappy_sound2social_InternalAudioCaptureService_00024Companion_nativeStopEncoder(
        JNIEnv* env, jobject /* this */) {
    if (!encoder || !outputFile) return -1;

    ogg_packet eos_packet;
    eos_packet.packet = nullptr;
    eos_packet.bytes = 0;
    eos_packet.b_o_s = 0;
    eos_packet.e_o_s = 1;
    eos_packet.granulepos = totalSamples;
    eos_packet.packetno = packetCount + 2;

    ogg_stream_packetin(&oggStream, &eos_packet);
    write_ogg_page_force();

    opus_encoder_destroy(encoder);
    encoder = nullptr;

    ogg_stream_clear(&oggStream);

    fclose(outputFile);
    outputFile = nullptr;

    LOGE("Encoder stopped");
    return 0;
}
