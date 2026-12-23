import { useCallback, useEffect, useRef, useState } from "react";
import {
  checkOverlayPermission,
  getLastDiagnostics,
  launchStillImageCamera,
  pickLocalImage,
  requestOverlayPermission,
  startOverlaySession,
  stopOverlaySession,
  type Diagnostics,
  type PickedImage,
} from "./poise";
import "./App.css";

function sleep(ms: number) {
  return new Promise((r) => setTimeout(r, ms));
}

export default function App() {
  const [picked, setPicked] = useState<PickedImage | null>(null);
  const [granted, setGranted] = useState<boolean | null>(null);
  const [opacity, setOpacity] = useState(50); // percent, default 50%
  const [diag, setDiag] = useState<Diagnostics | null>(null);
  const [log, setLog] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const mounted = useRef(true);

  const say = useCallback((line: string) => {
    setLog((prev) => [`${new Date().toLocaleTimeString()}  ${line}`, ...prev].slice(0, 40));
  }, []);

  const refreshDiag = useCallback(async () => {
    try {
      const d = await getLastDiagnostics();
      if (mounted.current) setDiag(d);
      return d;
    } catch (e) {
      say(`diagnostics error: ${String(e)}`);
      return null;
    }
  }, [say]);

  const refreshPermission = useCallback(async () => {
    try {
      const p = await checkOverlayPermission();
      if (mounted.current) setGranted(p.granted);
      return p.granted;
    } catch (e) {
      say(`permission check error: ${String(e)}`);
      return false;
    }
  }, [say]);

  // Initial state + clean resume: whenever Poise returns to the foreground
  // (e.g. back from the overlay-permission Settings screen), re-check both.
  useEffect(() => {
    mounted.current = true;
    void refreshPermission();
    void refreshDiag();
    const onFocus = () => {
      void refreshPermission();
      void refreshDiag();
    };
    const onVis = () => {
      if (document.visibilityState === "visible") onFocus();
    };
    window.addEventListener("focus", onFocus);
    document.addEventListener("visibilitychange", onVis);
    return () => {
      mounted.current = false;
      window.removeEventListener("focus", onFocus);
      document.removeEventListener("visibilitychange", onVis);
    };
  }, [refreshDiag, refreshPermission]);

  async function act(label: string, fn: () => Promise<void>) {
    setBusy(true);
    try {
      await fn();
    } catch (e) {
      say(`${label} FAILED: ${String(e)}`);
    } finally {
      setBusy(false);
      void refreshDiag();
    }
  }

  const onPick = () =>
    act("pick", async () => {
      const img = await pickLocalImage();
      if (img.cancelled) {
        say("Image pick cancelled");
        return;
      }
      setPicked(img);
      say(
        `Picked ${img.width}x${img.height} (aspect ${img.aspectRatio?.toFixed(3)}), copied ${img.copiedBytes} bytes → ${img.imagePath}`,
      );
    });

  const onRequestPermission = () =>
    act("request permission", async () => {
      say("Opening overlay-permission Settings for com.poise.app …");
      const p = await requestOverlayPermission();
      setGranted(p.granted);
      say(`Overlay permission after Settings: ${p.granted ? "GRANTED" : "not granted"}`);
    });

  const onStartAndCamera = () =>
    act("start overlay", async () => {
      if (!picked?.imagePath) throw new Error("Pick an image first");
      const ok = await refreshPermission();
      if (!ok) {
        say("Overlay permission missing — opening Settings instead of starting.");
        const p = await requestOverlayPermission();
        setGranted(p.granted);
        if (!p.granted) return;
      }
      await startOverlaySession(picked.imagePath, opacity / 100);
      say("startOverlaySession sent — waiting for overlay to attach …");
      // Attach-and-show BEFORE launching the camera (Gate 0 ordering):
      // poll diagnostics until the FGS has added the window.
      let d = await refreshDiag();
      for (let i = 0; d && !d.overlayAttached && i < 60; i++) {
        await sleep(50);
        d = await refreshDiag();
      }
      if (!d?.overlayAttached) {
        throw new Error(
          `Overlay did not attach within 3s. Diagnostics: ${JSON.stringify(d)}`,
        );
      }
      say(
        `Overlay attached ${d.windowWidthPx}x${d.windowHeightPx} type=${d.windowTypeName} flags=${d.windowFlagsHex} (${d.windowFlagNames}) windowAlpha=${d.windowAlpha} imageAlpha=${d.imageAlpha}`,
      );
      const cam = await launchStillImageCamera();
      say(`Camera launched: ${cam.action} → ${cam.resolvedComponent}`);
      void refreshDiag();
    });

  const onStop = () =>
    act("stop overlay", async () => {
      await stopOverlaySession();
      say("stopOverlaySession sent");
      await sleep(300);
      await refreshDiag();
    });

  return (
    <main className="gate0">
      <h1>Poise — Gate 0 overlay proof of concept</h1>
      <p className="sub">
        Minimal native-overlay test only. No feed, no Pinterest, no in-app camera.
      </p>

      <section className="card">
        <h2>1 · Reference image</h2>
        <button disabled={busy} onClick={onPick}>
          Pick local image (system picker)
        </button>
        {picked && !picked.cancelled ? (
          <div className="picked">
            {picked.previewDataUrl && <img src={picked.previewDataUrl} alt="Picked reference" />}
            <div>
              <div>
                {picked.width} × {picked.height} · aspect {picked.aspectRatio?.toFixed(3)} ·{" "}
                {picked.copiedBytes} bytes copied to app-private storage
              </div>
              <div className="mono">{picked.imagePath}</div>
            </div>
          </div>
        ) : (
          <p className="muted">No image picked yet.</p>
        )}
      </section>

      <section className="card">
        <h2>2 · Overlay permission</h2>
        <p>
          Status:{" "}
          <strong className={granted ? "ok" : "bad"}>
            {granted === null ? "…" : granted ? "GRANTED" : "NOT GRANTED"}
          </strong>{" "}
          <span className="muted">(Settings.canDrawOverlays)</span>
        </p>
        <div className="row">
          <button disabled={busy} onClick={() => void act("check permission", async () => void (await refreshPermission()))}>
            Check permission
          </button>
          <button disabled={busy} onClick={onRequestPermission}>
            Request overlay permission…
          </button>
        </div>
        <p className="muted">
          Poise needs “Display over other apps” so the reference stays visible over the native
          camera. Grant it for Poise in Settings, then return here.
        </p>
      </section>

      <section className="card">
        <h2>3 · Overlay session + native camera</h2>
        <label>
          Initial opacity: {opacity}%
          <input
            type="range"
            min={0}
            max={100}
            value={opacity}
            onChange={(e) => setOpacity(Number(e.currentTarget.value))}
          />
        </label>
        <div className="row">
          <button disabled={busy || !picked?.imagePath} onClick={onStartAndCamera}>
            Show overlay + open native camera
          </button>
          <button disabled={busy} onClick={onStop}>
            Stop overlay
          </button>
          <button disabled={busy} onClick={() => void refreshDiag()}>
            Refresh diagnostics
          </button>
        </div>
        <p className="muted">
          Flow: overlay attaches while Poise is foregrounded → diagnostics confirm → native
          still-image camera (<span className="mono">android.media.action.STILL_IMAGE_CAMERA</span>)
          launches. Drag / pinch / opacity / lock / hide / reset / close live on the overlay pill.
        </p>
      </section>

      {diag && (
        <section className="card">
          <h2>Diagnostics</h2>
          <pre className="mono diag">{JSON.stringify(diag, null, 2)}</pre>
        </section>
      )}

      <section className="card">
        <h2>Log</h2>
        <div className="log mono">
          {log.length === 0 ? <div className="muted">—</div> : log.map((l, i) => <div key={i}>{l}</div>)}
        </div>
      </section>
    </main>
  );
}
