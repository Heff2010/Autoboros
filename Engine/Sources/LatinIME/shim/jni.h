// A minimal stand-in for the Java Native Interface header.
//
// The LatinIME engine in ../src was written to be called from Java, so a few
// of its files take a JNIEnv and Java arrays. There is no Java here. This file
// gives those files the types they expect, backed by plain C arrays, so the
// engine builds unchanged for iOS and Linux. Only the calls the engine makes
// on our path do real work (reading and writing int and float arrays); the
// rest, used for logging to Java and for features we don't call, do nothing.
//
// Written for Autoboros. Not part of the upstream LatinIME source.

#ifndef AUTOBOROS_JNI_SHIM_H
#define AUTOBOROS_JNI_SHIM_H

#include <cstdint>
#include <cstring>

typedef int32_t jint;
typedef int64_t jlong;
typedef uint8_t jboolean;
typedef float jfloat;
typedef jint jsize;

#define JNI_FALSE 0
#define JNI_TRUE 1

class _jobject {};
class _jclass : public _jobject {};
class _jstring : public _jobject {};
// An array is a pointer to caller-owned storage and its element count.
class _jarray : public _jobject {
 public:
    void *data = nullptr;
    jsize length = 0;
};
class _jintArray : public _jarray {};
class _jfloatArray : public _jarray {};
class _jbooleanArray : public _jarray {};
class _jobjectArray : public _jarray {};

typedef _jobject *jobject;
typedef _jclass *jclass;
typedef _jstring *jstring;
typedef _jarray *jarray;
typedef _jintArray *jintArray;
typedef _jfloatArray *jfloatArray;
typedef _jbooleanArray *jbooleanArray;
typedef _jobjectArray *jobjectArray;

struct _jmethodID;
typedef _jmethodID *jmethodID;

struct JNIEnv {
    jsize GetArrayLength(jarray array) { return array ? array->length : 0; }

    void GetIntArrayRegion(jintArray array, jsize start, jsize length, jint *buffer) {
        copyOut(array, start, length, buffer);
    }
    void GetFloatArrayRegion(jfloatArray array, jsize start, jsize length, jfloat *buffer) {
        copyOut(array, start, length, buffer);
    }
    void GetBooleanArrayRegion(jbooleanArray array, jsize start, jsize length, jboolean *buffer) {
        copyOut(array, start, length, buffer);
    }
    void SetIntArrayRegion(jintArray array, jsize start, jsize length, const jint *buffer) {
        copyIn(array, start, length, buffer);
    }
    void SetFloatArrayRegion(jfloatArray array, jsize start, jsize length, const jfloat *buffer) {
        copyIn(array, start, length, buffer);
    }
    void SetBooleanArrayRegion(jbooleanArray array, jsize start, jsize length,
            const jboolean *buffer) {
        copyIn(array, start, length, buffer);
    }

    // Java strings, classes and objects: never used on our path.
    jsize GetStringLength(jstring) { return 0; }
    jsize GetStringUTFLength(jstring) { return 0; }
    void GetStringUTFRegion(jstring, jsize, jsize, char *buffer) { if (buffer) buffer[0] = 0; }
    jstring NewStringUTF(const char *) { return nullptr; }
    jclass FindClass(const char *) { return nullptr; }
    jmethodID GetMethodID(jclass, const char *, const char *) { return nullptr; }
    jmethodID GetStaticMethodID(jclass, const char *, const char *) { return nullptr; }
    void ExceptionClear() {}
    void DeleteLocalRef(jobject) {}
    jobject GetObjectArrayElement(jobjectArray, jsize) { return nullptr; }
    void SetObjectArrayElement(jobjectArray, jsize, jobject) {}
    jintArray NewIntArray(jsize) { return nullptr; }
    jbooleanArray NewBooleanArray(jsize) { return nullptr; }
    jobjectArray NewObjectArray(jsize, jclass, jobject) { return nullptr; }
    jobject NewObject(jclass, jmethodID, ...) { return nullptr; }
    jboolean CallBooleanMethod(jobject, jmethodID, ...) { return JNI_FALSE; }
    jint CallStaticIntMethod(jclass, jmethodID, ...) { return 0; }

 private:
    template <typename T>
    static void copyOut(jarray array, jsize start, jsize length, T *buffer) {
        if (!array || !array->data || start < 0 || length < 0 || start + length > array->length) {
            return;
        }
        std::memcpy(buffer, static_cast<T *>(array->data) + start, sizeof(T) * length);
    }
    template <typename T>
    static void copyIn(jarray array, jsize start, jsize length, const T *buffer) {
        if (!array || !array->data || start < 0 || length < 0 || start + length > array->length) {
            return;
        }
        std::memcpy(static_cast<T *>(array->data) + start, buffer, sizeof(T) * length);
    }
};

#endif // AUTOBOROS_JNI_SHIM_H
