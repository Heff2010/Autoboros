// The C interface in include/latinime_c.h. It does the jobs that LatinIME's
// Java code did on Android: building the key proximity grid, setting the
// suggestion options, and reading back the results.
//
// Written for Autoboros. The grid and option values follow Android's
// ProximityInfo.java and BinaryDictionary.java so the engine behaves as it
// did there.

#include "latinime_c.h"

#include <algorithm>
#include <cstdio>
#include <memory>
#include <vector>

#include "jni.h"
#include "defines.h"
#include "dictionary/property/ngram_context.h"
#include "dictionary/structure/dictionary_structure_with_buffer_policy_factory.h"
#include "suggest/core/dictionary/dictionary.h"
#include "suggest/core/layout/proximity_info.h"
#include "suggest/core/result/suggestion_results.h"
#include "suggest/core/session/dic_traverse_session.h"
#include "suggest/core/suggest_options.h"
#include "utils/autocorrection_threshold_utils.h"
#include "utils/int_array_view.h"

using namespace latinime;

static_assert(LIME_MAX_WORD_LENGTH == MAX_WORD_LENGTH, "word length must match the engine");
static_assert(LIME_MAX_RESULTS == MAX_RESULTS, "result count must match the engine");

namespace {

// Android's values: config_keyboard_grid_width/height and
// ProximityInfo.SEARCH_DISTANCE.
const int GRID_WIDTH = 32;
const int GRID_HEIGHT = 16;
const float SEARCH_DISTANCE = 1.2f;

template <typename T, typename Array>
Array wrap(std::vector<T> &values) {
    Array array;
    array.data = values.data();
    array.length = static_cast<jsize>(values.size());
    return array;
}

JNIEnv sEnv;

} // namespace

struct LIMEDictionary {
    std::unique_ptr<Dictionary> dictionary;
    int fileSize;
};

struct LIMEKeyboard {
    std::unique_ptr<ProximityInfo> proximityInfo;
};

struct LIMESession {
    LIMEDictionary *dictionary;
    std::unique_ptr<DicTraverseSession> traverseSession;
};

extern "C" {

LIMEDictionary *lime_dictionary_open(const char *path) {
    FILE *file = fopen(path, "rb");
    if (!file) return nullptr;
    fseek(file, 0, SEEK_END);
    const long size = ftell(file);
    fclose(file);
    if (size <= 0) return nullptr;
    auto policy = DictionaryStructureWithBufferPolicyFactory::newPolicyForExistingDictFile(
            path, 0 /* offset */, static_cast<int>(size), false /* isUpdatable */);
    if (!policy) return nullptr;
    auto *result = new LIMEDictionary();
    result->dictionary.reset(new Dictionary(&sEnv, std::move(policy)));
    result->fileSize = static_cast<int>(size);
    return result;
}

void lime_dictionary_close(LIMEDictionary *dictionary) {
    delete dictionary;
}

int lime_word_probability(const LIMEDictionary *dictionary, const int *codePoints, int length) {
    if (!dictionary || length <= 0 || length > MAX_WORD_LENGTH) return LIME_NOT_A_PROBABILITY;
    return dictionary->dictionary->getProbability(CodePointArrayView(codePoints, length));
}

LIMEKeyboard *lime_keyboard_create(int keyboardWidth, int keyboardHeight,
        int mostCommonKeyWidth, int mostCommonKeyHeight, int keyCount, const int *codePoints,
        const int *xs, const int *ys, const int *widths, const int *heights) {
    if (keyCount <= 0 || keyCount > MAX_KEY_COUNT_IN_A_KEYBOARD) return nullptr;

    // For each grid cell, the keys whose edge is within SEARCH_DISTANCE key
    // widths of the cell's center (ProximityInfo.computeNearestNeighbors).
    const int cellWidth = (keyboardWidth + GRID_WIDTH - 1) / GRID_WIDTH;
    const int cellHeight = (keyboardHeight + GRID_HEIGHT - 1) / GRID_HEIGHT;
    const int threshold = static_cast<int>(mostCommonKeyWidth * SEARCH_DISTANCE);
    std::vector<int> proximityChars(GRID_WIDTH * GRID_HEIGHT * MAX_PROXIMITY_CHARS_SIZE,
            NOT_A_CODE_POINT);
    for (int row = 0; row < GRID_HEIGHT; ++row) {
        for (int column = 0; column < GRID_WIDTH; ++column) {
            const int centerX = column * cellWidth + cellWidth / 2;
            const int centerY = row * cellHeight + cellHeight / 2;
            int count = 0;
            for (int k = 0; k < keyCount && count < MAX_PROXIMITY_CHARS_SIZE; ++k) {
                const int edgeX = std::min(std::max(centerX, xs[k]), xs[k] + widths[k]);
                const int edgeY = std::min(std::max(centerY, ys[k]), ys[k] + heights[k]);
                const int dx = centerX - edgeX, dy = centerY - edgeY;
                if (dx * dx + dy * dy < threshold * threshold) {
                    proximityChars[(row * GRID_WIDTH + column) * MAX_PROXIMITY_CHARS_SIZE
                            + count++] = codePoints[k];
                }
            }
        }
    }

    std::vector<int> keyXs(xs, xs + keyCount), keyYs(ys, ys + keyCount);
    std::vector<int> keyWidths(widths, widths + keyCount);
    std::vector<int> keyHeights(heights, heights + keyCount);
    std::vector<int> keyCodes(codePoints, codePoints + keyCount);
    auto proximityArray = wrap<int, _jintArray>(proximityChars);
    auto xArray = wrap<int, _jintArray>(keyXs), yArray = wrap<int, _jintArray>(keyYs);
    auto widthArray = wrap<int, _jintArray>(keyWidths);
    auto heightArray = wrap<int, _jintArray>(keyHeights);
    auto codeArray = wrap<int, _jintArray>(keyCodes);

    auto *result = new LIMEKeyboard();
    // No sweet-spot data: Android's own themes since 4.0 pass none either.
    result->proximityInfo.reset(new ProximityInfo(&sEnv, keyboardWidth, keyboardHeight,
            GRID_WIDTH, GRID_HEIGHT, mostCommonKeyWidth, mostCommonKeyHeight, &proximityArray,
            keyCount, &xArray, &yArray, &widthArray, &heightArray, &codeArray,
            nullptr, nullptr, nullptr));
    return result;
}

void lime_keyboard_destroy(LIMEKeyboard *keyboard) {
    delete keyboard;
}

LIMESession *lime_session_create(LIMEDictionary *dictionary) {
    if (!dictionary) return nullptr;
    auto *result = new LIMESession();
    result->dictionary = dictionary;
    result->traverseSession.reset(static_cast<DicTraverseSession *>(
            DicTraverseSession::getSessionInstance(&sEnv, nullptr, dictionary->fileSize)));
    return result;
}

void lime_session_destroy(LIMESession *session) {
    delete session;
}

int lime_suggest(LIMESession *session, const LIMEKeyboard *keyboard, const int *codePoints,
        const int *xs, const int *ys, int length, LIMESuggestion *out, int maxCount) {
    if (!session || !keyboard || length <= 0 || length > MAX_WORD_LENGTH || maxCount <= 0) {
        return 0;
    }
    std::vector<int> inputCodes(codePoints, codePoints + length);
    std::vector<int> inputXs(xs, xs + length), inputYs(ys, ys + length);
    std::vector<int> times(length), pointerIds(length, 0);
    for (int i = 0; i < length; ++i) times[i] = i * 100;

    // BinaryDictionary.java's options for typing: not a gesture, normal edit
    // distance, offensive words blocked, full weight for the one language.
    int options[] = {0 /* IS_GESTURE */, 0 /* USE_FULL_EDIT_DISTANCE */,
            1 /* BLOCK_OFFENSIVE_WORDS */, 0 /* SPACE_AWARE_GESTURE_ENABLED */,
            1000 /* WEIGHT_FOR_LOCALE_IN_THOUSANDS */};
    const SuggestOptions suggestOptions(options, NELEMS(options));
    const NgramContext ngramContext;
    SuggestionResults results(MAX_RESULTS);
    session->dictionary->dictionary->getSuggestions(keyboard->proximityInfo.get(),
            session->traverseSession.get(), inputXs.data(), inputYs.data(), times.data(),
            pointerIds.data(), inputCodes.data(), length, &ngramContext, &suggestOptions,
            NOT_A_WEIGHT_OF_LANG_MODEL_VS_SPATIAL_MODEL, &results);

    // Read the results the way the Java side did.
    std::vector<int> count(1, 0), words(MAX_WORD_LENGTH * MAX_RESULTS, 0);
    std::vector<int> scores(MAX_RESULTS, 0), spaces(MAX_RESULTS, 0), kinds(MAX_RESULTS, 0);
    std::vector<int> confidence(1, 0);
    std::vector<float> weight(1, NOT_A_WEIGHT_OF_LANG_MODEL_VS_SPATIAL_MODEL);
    auto countArray = wrap<int, _jintArray>(count), wordArray = wrap<int, _jintArray>(words);
    auto scoreArray = wrap<int, _jintArray>(scores), spaceArray = wrap<int, _jintArray>(spaces);
    auto kindArray = wrap<int, _jintArray>(kinds);
    auto confidenceArray = wrap<int, _jintArray>(confidence);
    auto weightArray = wrap<float, _jfloatArray>(weight);
    results.outputSuggestions(&sEnv, &countArray, &wordArray, &scoreArray, &spaceArray,
            &kindArray, &confidenceArray, &weightArray);

    std::vector<LIMESuggestion> found;
    for (int i = 0; i < count[0]; ++i) {
        LIMESuggestion suggestion = {};
        const int *word = &words[i * MAX_WORD_LENGTH];
        while (suggestion.length < MAX_WORD_LENGTH && word[suggestion.length] != 0) {
            suggestion.codePoints[suggestion.length] = word[suggestion.length];
            ++suggestion.length;
        }
        suggestion.score = scores[i];
        suggestion.kind = kinds[i];
        found.push_back(suggestion);
    }
    // Highest score first; on a tie, the shorter word (SuggestedWord::Comparator).
    std::stable_sort(found.begin(), found.end(),
            [](const LIMESuggestion &a, const LIMESuggestion &b) {
                if (a.score != b.score) return a.score > b.score;
                return a.length < b.length;
            });
    const int written = std::min(maxCount, static_cast<int>(found.size()));
    std::copy(found.begin(), found.begin() + written, out);
    return written;
}

float lime_normalized_score(const int *typed, int typedLength, const int *word, int wordLength,
        int score) {
    return AutocorrectionThresholdUtils::calcNormalizedScore(typed, typedLength, word,
            wordLength, score);
}

} // extern "C"
