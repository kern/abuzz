#include "ToneControl.h"
#include <stdatomic.h>
#include <stdlib.h>

struct ToneControl {
    _Atomic double gain;
    _Atomic bool silent;
};

ToneControl *ToneControlCreate(double gain) {
    ToneControl *control = malloc(sizeof(*control));
    if (!control) return NULL;
    atomic_init(&control->gain, gain);
    atomic_init(&control->silent, false);
    // Never introduce a hidden lock into the audio render callback.
    if (!atomic_is_lock_free(&control->gain) || !atomic_is_lock_free(&control->silent)) {
        free(control);
        return NULL;
    }
    return control;
}

void ToneControlDestroy(ToneControl *control) { free(control); }
double ToneControlGetGain(ToneControl *control) { return atomic_load_explicit(&control->gain, memory_order_relaxed); }
void ToneControlSetGain(ToneControl *control, double gain) { atomic_store_explicit(&control->gain, gain, memory_order_relaxed); }
bool ToneControlIsSilent(ToneControl *control) { return atomic_load_explicit(&control->silent, memory_order_acquire); }
void ToneControlMarkSilent(ToneControl *control) { atomic_store_explicit(&control->silent, true, memory_order_release); }
