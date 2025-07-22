cmake_minimum_required(VERSION 3.4.1)

# Build JNI bridge
add_library(opus_jni SHARED
    opus_encoder.cpp
)

# Link log library (for __android_log_print)
find_library(log-lib log)

# Import libopus and libogg
add_library(opus STATIC IMPORTED)
set_target_properties(opus PROPERTIES IMPORTED_LOCATION
    ${CMAKE_SOURCE_DIR}/../jniLibs/${ANDROID_ABI}/libopus.so
)

add_library(ogg STATIC IMPORTED)
set_target_properties(ogg PROPERTIES IMPORTED_LOCATION
    ${CMAKE_SOURCE_DIR}/../jniLibs/${ANDROID_ABI}/libogg.so
)

# Include the folder where opus.h and ogg headers live
target_include_directories(opus_jni PRIVATE
    ${CMAKE_SOURCE_DIR}/include
)

# Link against Opus, Ogg, and Android log
target_link_libraries(opus_jni
    opus
    ogg
    ${log-lib}
)
