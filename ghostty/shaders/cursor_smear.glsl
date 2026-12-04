// Cursor trail for Ghostty (1.2+): when the cursor jumps, a tapered smear
// runs from the old position to the new one and fades out.
// Small moves (typing, one line up/down) are left alone.

const float DURATION = 0.32;   // seconds the trail lasts
const float MIN_JUMP = 1.5;    // in cursor heights; shorter moves get no trail
const float OPACITY = 0.75;

float sdSegment(vec2 p, vec2 a, vec2 b, out float h) {
    vec2 pa = p - a, ba = b - a;
    h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdBox(vec2 p, vec2 halfSize) {
    vec2 d = abs(p) - halfSize;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    fragColor = texture(iChannel0, fragCoord / iResolution.xy);

    // iCurrentCursor: xy = top-left corner (y grows upward), zw = size.
    vec2 size = iCurrentCursor.zw;
    vec2 cur = iCurrentCursor.xy + vec2(0.5, -0.5) * size;
    vec2 prev = iPreviousCursor.xy + vec2(0.5, -0.5) * iPreviousCursor.zw;

    float t = clamp((iTime - iTimeCursorChange) / DURATION, 0.0, 1.0);
    if (t >= 1.0 || distance(cur, prev) < size.y * MIN_JUMP) return;

    // The tail catches up with the head (ease-out), so the smear shrinks.
    float ease = 1.0 - pow(1.0 - t, 3.0);
    vec2 tail = mix(prev, cur, ease);

    float h;
    float d = sdSegment(fragCoord, cur, tail, h);
    float width = max(size.x, size.y * 0.5);       // beam cursors are thin
    float r = mix(width * 0.5, width * 0.12, h);    // thick at head, thin at tail
    float alpha = (1.0 - smoothstep(r - 1.0, r + 1.0, d)) * (1.0 - t) * OPACITY;

    // Leave the cursor cell itself to the terminal.
    if (sdBox(fragCoord - cur, size * 0.5) <= 0.0) alpha = 0.0;

    fragColor = mix(fragColor, vec4(iCurrentCursorColor.rgb, 1.0), alpha);
}
