// QuartzCore's exported default for CAFrameRateRange, absent from the iOS 13.1 runtime.
// Keep the exact C layout: three floats { minimum, maximum, preferred }, all zero.
typedef struct CAFrameRateRange {
    float minimum;
    float maximum;
    float preferred;
} CAFrameRateRange;

const CAFrameRateRange CAFrameRateRangeDefault = { 0.0f, 0.0f, 0.0f };
