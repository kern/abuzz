#include <stdbool.h>

/// Passes the volume to the audio thread, and word of silence back, without locks.
/// In C because Swift's own atomics need macOS 15.
typedef struct ToneControl ToneControl;
ToneControl *_Nullable ToneControlCreate(double gain);
void ToneControlDestroy(ToneControl *_Nonnull control);
double ToneControlGetGain(ToneControl *_Nonnull control);
void ToneControlSetGain(ToneControl *_Nonnull control, double gain);
bool ToneControlIsSilent(ToneControl *_Nonnull control);
void ToneControlMarkSilent(ToneControl *_Nonnull control);
