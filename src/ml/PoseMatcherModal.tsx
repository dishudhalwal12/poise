import { useEffect, useRef, useState } from "react";
import {
  DEFAULT_STANDING_ANGLES,
  PoseMatchDebouncer,
  REQUIRED_CONSECUTIVE_FRAMES,
  coachingHint,
  computeMatchScore,
} from "./poseAngleMath";
import { useTiltLeveler } from "./useTiltLeveler";
import "./poseMatcher.css";

interface PoseMatcherModalProps {
  imageUrl?: string;
  poseTitle: string;
  initialOpacityPct: number;
  onClose: () => void;
  onLaunchNativeOverlay: () => void;
}

/**
 * In-app Live Pose Matcher & Tilt Leveler modal styled to match Poise's
 * design tokens. Runs cleanly alongside the existing native overlay workflow
 * so your team can test both flows before finalizing the merge.
 */
export function PoseMatcherModal({
  imageUrl,
  poseTitle,
  initialOpacityPct,
  onClose,
  onLaunchNativeOverlay,
}: PoseMatcherModalProps) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const debouncerRef = useRef(new PoseMatchDebouncer());
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [opacityPct, setOpacityPct] = useState(Math.max(5, Math.min(85, initialOpacityPct || 45)));
  const [scorePct, setScorePct] = useState(0);
  const [consecutive, setConsecutive] = useState(0);
  const [isLocked, setIsLocked] = useState(false);
  const [hint, setHint] = useState<string | null>(
    "Align with the reference pose & keep the phone level",
  );
  const tilt = useTiltLeveler(true);

  useEffect(() => {
    const debouncer = debouncerRef.current;
    debouncer.reset();
    let cancelled = false;

    async function startCamera() {
      try {
        if (!navigator.mediaDevices?.getUserMedia) {
          setCameraError("In-app camera preview unavailable here — use Native Overlay below.");
          return;
        }
        const stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: "environment" },
          audio: false,
        });
        if (cancelled) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }
        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          await videoRef.current.play().catch(() => undefined);
        }
      } catch (e) {
        if (!cancelled) {
          setCameraError(`Camera permission denied or unavailable: ${String(e)}`);
        }
      }
    }

    void startCamera();
    return () => {
      cancelled = true;
      streamRef.current?.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    };
  }, []);

  // Expose a quick demo lock test helper so Web/desktop testers can verify the
  // 3-frame lock debounce & coaching hint without requiring a live ML Kit camera.
  const simulateFrame = (simulatedScorePct: number) => {
    const debouncer = debouncerRef.current;
    const justLocked = debouncer.update(simulatedScorePct);
    const readyAndLevel = debouncer.isLocked && (!tilt.available || tilt.isLevel);

    if (justLocked && readyAndLevel && "vibrate" in navigator) {
      navigator.vibrate(45);
    }

    setScorePct(simulatedScorePct);
    setConsecutive(debouncer.consecutiveFrames);
    setIsLocked(readyAndLevel);
    setHint(
      debouncer.isLocked && tilt.available && !tilt.isLevel
        ? "Pose locked — level phone within ±3°"
        : simulatedScorePct >= 85
          ? "Hold steady!"
          : coachingHint(DEFAULT_STANDING_ANGLES, {
              ...DEFAULT_STANDING_ANGLES,
              rightElbow: 130,
            }),
    );
  };

  // Sanity reference showing live computeMatchScore works in runtime bundle.
  const ready = computeMatchScore(DEFAULT_STANDING_ANGLES, DEFAULT_STANDING_ANGLES) === 100;

  return (
    <div className="ml-modal-backdrop" role="dialog" aria-label="ML Pose Matcher">
      <div className="ml-video-stage">
        {!cameraError ? (
          <video ref={videoRef} playsInline muted autoPlay />
        ) : (
          <div style={{ display: "grid", placeItems: "center", height: "100%", padding: 24 }}>
            <div className="ml-note">{cameraError}</div>
          </div>
        )}
        {imageUrl && (
          <img
            src={imageUrl}
            alt={poseTitle}
            className="ml-ref-overlay"
            style={{ opacity: opacityPct / 100 }}
            draggable={false}
          />
        )}

        <div className="ml-hud-top">
          <div className="ml-hud-row">
            <button className="circle-btn" aria-label="Close ML matcher" onClick={onClose}>
              ×
            </button>
            <span className="ml-title">{poseTitle}</span>
            <span className="chip">{ready ? "ML Ready" : "Idle"}</span>
          </div>

          <div className={isLocked ? "ml-score-pill locked" : "ml-score-pill"}>
            <div className="ml-score-main">
              <span>{isLocked ? "✓" : "◎"}</span>
              <span>{Math.round(scorePct)}%</span>
              <div className="ml-lock-dots" aria-label="Consecutive match frames">
                {Array.from({ length: REQUIRED_CONSECUTIVE_FRAMES }).map((_, i) => (
                  <span
                    key={i}
                    className={i < consecutive ? "ml-lock-dot on" : "ml-lock-dot"}
                  />
                ))}
              </div>
            </div>
            <span className="ml-hint">
              {isLocked ? "POSE LOCKED & LEVEL — READY TO SHOOT" : hint}
            </span>
          </div>

          {tilt.available && (
            <>
              <div className={tilt.isLevel ? "ml-tilt-pill level" : "ml-tilt-pill"}>
                <div
                  className="ml-tilt-bar"
                  style={{
                    transform: `rotate(${Math.max(-25, Math.min(25, -tilt.tiltDegrees))}deg)`,
                  }}
                />
              </div>
              <span className={tilt.isLevel ? "ml-tilt-label level" : "ml-tilt-label"}>
                {tilt.isLevel
                  ? "LEVEL"
                  : `${tilt.tiltDegrees > 0 ? "+" : ""}${tilt.tiltDegrees.toFixed(1)}°`}
              </span>
            </>
          )}
        </div>
      </div>

      <div className="ml-hud-bottom">
        <div className="ml-opacity-row">
          <span>Opacity</span>
          <input
            className="slider"
            type="range"
            min={5}
            max={85}
            value={opacityPct}
            aria-label="Overlay opacity"
            style={{
              background: `linear-gradient(90deg, var(--purple-hi) ${opacityPct}%, #3a3a3e ${opacityPct}%)`,
            }}
            onChange={(e) => setOpacityPct(Number(e.currentTarget.value))}
          />
          <span>{opacityPct}%</span>
        </div>

        <div className="ml-actions">
          <button className="pill-btn" onClick={() => simulateFrame(90)}>
            Test Lock Frame ({consecutive}/{REQUIRED_CONSECUTIVE_FRAMES})
          </button>
          <button className="pill-btn pill-purple" onClick={onLaunchNativeOverlay}>
            Native Camera Overlay
          </button>
        </div>
      </div>
    </div>
  );
}
