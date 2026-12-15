// A small C interface to Android's LatinIME correction engine, so Swift can
// call it without Java. Written for Autoboros; the engine itself is in ../src.
//
// Coordinates are integers in any unit, as long as keys and touches use the
// same one. Nothing here is thread-safe: use each session from one thread at
// a time.

#ifndef AUTOBOROS_LATINIME_C_H
#define AUTOBOROS_LATINIME_C_H

#ifdef __cplusplus
extern "C" {
#endif

enum {
    LIME_MAX_WORD_LENGTH = 48,
    LIME_MAX_RESULTS = 18,
    /// Use for a character typed without a touch point.
    LIME_NOT_A_COORDINATE = -1,
    /// lime_word_probability's answer for a word that isn't in the dictionary.
    LIME_NOT_A_PROBABILITY = -1,
};

/// The low byte of LIMESuggestion.kind.
enum {
    LIME_KIND_MASK = 0xFF,
    LIME_KIND_TYPED = 0,
    LIME_KIND_CORRECTION = 1,
    LIME_KIND_COMPLETION = 2,
    /// A dictionary shortcut that always wins, such as "im" -> "I'm".
    LIME_KIND_WHITELIST = 3,
    LIME_KIND_SHORTCUT = 7,
};

/// Flags in the high bits of LIMESuggestion.kind.
enum {
    LIME_FLAG_POSSIBLY_OFFENSIVE = (int)0x80000000,
    LIME_FLAG_EXACT_MATCH = 0x40000000,
    LIME_FLAG_APPROPRIATE_FOR_AUTOCORRECTION = 0x10000000,
};

typedef struct LIMEDictionary LIMEDictionary;
typedef struct LIMEKeyboard LIMEKeyboard;
typedef struct LIMESession LIMESession;

typedef struct {
    int codePoints[LIME_MAX_WORD_LENGTH];
    int length;
    int score;
    int kind;
} LIMESuggestion;

/// Memory-maps a LatinIME binary dictionary. Returns NULL if it can't be read.
LIMEDictionary *lime_dictionary_open(const char *path);
void lime_dictionary_close(LIMEDictionary *dictionary);

/// The word's probability, or LIME_NOT_A_PROBABILITY if it isn't a word.
/// The match is exact, including case.
int lime_word_probability(const LIMEDictionary *dictionary, const int *codePoints, int length);

/// Describes the letter keys. Each key is a rectangle (x, y, width, height)
/// and the character it types.
LIMEKeyboard *lime_keyboard_create(int keyboardWidth, int keyboardHeight,
        int mostCommonKeyWidth, int mostCommonKeyHeight, int keyCount, const int *codePoints,
        const int *xs, const int *ys, const int *widths, const int *heights);
void lime_keyboard_destroy(LIMEKeyboard *keyboard);

LIMESession *lime_session_create(LIMEDictionary *dictionary);
void lime_session_destroy(LIMESession *session);

/// Suggestions for a typed word, best first. xs and ys are the touch points
/// (LIME_NOT_A_COORDINATE for none). Returns how many were written to out.
int lime_suggest(LIMESession *session, const LIMEKeyboard *keyboard, const int *codePoints,
        const int *xs, const int *ys, int length, LIMESuggestion *out, int maxCount);

/// Android's auto-correction confidence for replacing `typed` with a
/// suggestion of the given score. Compare it with the threshold.
float lime_normalized_score(const int *typed, int typedLength, const int *word, int wordLength,
        int score);

#ifdef __cplusplus
}
#endif

#endif // AUTOBOROS_LATINIME_C_H
