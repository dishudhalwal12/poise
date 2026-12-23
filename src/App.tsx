import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import onboardingLeft from "./assets/onboarding-left.jpg";
import onboardingRight from "./assets/onboarding-right.jpg";
import {
  checkOverlayPermission,
  dbClearAll,
  dbLoadState,
  dbSetOverlayOpacity,
  dbUpsertItem,
  getLastDiagnostics,
  getPendingShares,
  getPreviews,
  launchStillImageCamera,
  pickMultipleImages,
  requestOverlayPermission,
  startOverlaySession,
  stopOverlaySession,
  type Diagnostics,
  type PhotoItem,
  type PhotoStatus,
} from "./poise";
import { PoseMatcherModal } from "./ml/PoseMatcherModal";
import "./App.css";

/* ---------------- icons (inline SVG, stroke 2) ---------------- */
const S = {
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 2,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  viewBox: "0 0 24 24",
};
const IconX = () => (
  <svg {...S}><line x1="18" y1="6" x2="6" y2="18" /><line x1="6" y1="6" x2="18" y2="18" /></svg>
);
const IconCamera = () => (
  <svg {...S}><path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z" /><circle cx="12" cy="13" r="4" /></svg>
);
const IconHeart = ({ filled = true }: { filled?: boolean }) => (
  <svg viewBox="0 0 24 24" fill={filled ? "currentColor" : "none"} stroke="currentColor" strokeWidth="2" strokeLinejoin="round">
    <path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z" />
  </svg>
);
const IconPlus = () => (
  <svg {...S}><line x1="12" y1="5" x2="12" y2="19" /><line x1="5" y1="12" x2="19" y2="12" /></svg>
);
const IconChevronLeft = () => (
  <svg {...S}><polyline points="15 18 9 12 15 6" /></svg>
);
const IconChevronsRight = () => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"><polyline points="2 5 8 12 2 19" opacity=".2" /><polyline points="6 5 12 12 6 19" opacity=".4" /><polyline points="10 5 16 12 10 19" opacity=".65" /></svg>
);
const IconFlame = () => (
  <svg {...S}><path d="M12 22c3.9 0 6.5-2.6 6.5-6.2 0-2.7-1.7-5-3.2-6.5-1.3-1.3-2.5-3.1-2.5-6.1-2.9 1.6-4.7 4.4-4.7 7.1-.9-.4-1.6-1.1-2-2.2-.5 1.3-.8 2.7-.8 4.1C5.3 18.9 8.1 22 12 22z" /><path d="M11.2 17.8a2.4 2.4 0 0 0 2.4-2.4c0-1.1-.7-2-1.4-2.8-.5.9-1 1.6-1 2.8" /></svg>
);
const IconImagePlus = () => (
  <svg {...S}>
    <rect x="3" y="3" width="18" height="18" rx="3" />
    <circle cx="8.5" cy="8.5" r="1.6" />
    <polyline points="21 15 16 10 5 21" />
    <line x1="19" y1="5" x2="19" y2="11" /><line x1="16" y1="8" x2="22" y2="8" />
  </svg>
);
const IconRefresh = () => (
  <svg {...S}><polyline points="23 4 23 10 17 10" /><path d="M20.49 15a9 9 0 1 1-2.12-9.36L23 10" /></svg>
);
const IconCheck = () => (
  <svg {...S}><polyline points="20 6 9 17 4 12" /></svg>
);
const IconFlameF = () => (
  <svg viewBox="0 0 24 24" fill="currentColor"><path d="M13.5.67s.74 2.65.74 4.8c0 2.06-1.35 3.73-3.41 3.73-2.07 0-3.63-1.67-3.63-3.73l.03-.36C5.21 7.51 4 10.62 4 14c0 4.42 3.58 8 8 8s8-3.58 8-8C20 8.61 17.41 3.8 13.5.67zM11.71 19c-1.78 0-3.22-1.4-3.22-3.14 0-1.62 1.05-2.76 2.81-3.12 1.77-.36 3.6-1.21 4.62-2.58.39 1.29.59 2.65.59 4.04 0 2.65-2.15 4.8-4.8 4.8z"/></svg>
);
const IconPersonF = () => (
  <svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 12c2.21 0 4-1.79 4-4s-1.79-4-4-4-4 1.79-4 4 1.79 4 4 4zm0 2c-2.67 0-8 1.34-8 4v2h16v-2c0-2.66-5.33-4-8-4z"/></svg>
);
const IconImageF = () => (
  <svg viewBox="0 0 24 24" fill="currentColor"><path d="M21 19V5c0-1.1-.9-2-2-2H5c-1.1 0-2 .9-2 2v14c0 1.1.9 2 2 2h14c1.1 0 2-.9 2-2zM8.5 13.5l2.5 3.01L14.5 12l4.5 6H5l3.5-4.5z"/></svg>
);
const IconCrop = () => (
  <svg {...S}><path d="M6 2v14a2 2 0 0 0 2 2h14" /><path d="M18 22V8a2 2 0 0 0-2-2H2" /></svg>
);
const IconCalendar = () => (
  <svg {...S}><rect x="3" y="4" width="18" height="18" rx="2" /><line x1="16" y1="2" x2="16" y2="6" /><line x1="8" y1="2" x2="8" y2="6" /><line x1="3" y1="10" x2="21" y2="10" /></svg>
);
const IconUndo = () => (
  <svg {...S}><polyline points="9 14 4 9 9 4" /><path d="M20 20v-7a4 4 0 0 0-4-4H4" /></svg>
);

type Tab = "onboarding" | "feed" | "wishlist" | "import" | "settings" | "detail";

interface UndoSnap {
  item: PhotoItem;
}

function sleep(ms: number) {
  return new Promise((r) => setTimeout(r, ms));
}
function fmtDate(ts: number) {
  try {
    return new Date(ts).toLocaleDateString(undefined, { month: "short", day: "numeric", year: "numeric" });
  } catch {
    return "";
  }
}

export default function App() {
  const [tab, setTab] = useState<Tab>("onboarding");
  const [items, setItems] = useState<PhotoItem[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [detailId, setDetailId] = useState<string | null>(null);
  const [detailBack, setDetailBack] = useState<Tab>("wishlist");
  const [granted, setGranted] = useState<boolean | null>(null);
  const [opacityPct, setOpacityPct] = useState(50);
  const [diag, setDiag] = useState<Diagnostics | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [toast, setToast] = useState<{ msg: string; undo?: UndoSnap } | null>(null);
  const [drag, setDrag] = useState<{ dx: number; dy: number } | null>(null);
  const [pinterestOpen, setPinterestOpen] = useState(false);
  const [confirmClear, setConfirmClear] = useState(false);
  const [busy, setBusy] = useState(false);
  const [mlItem, setMlItem] = useState<PhotoItem | null>(null);
  const dragStart = useRef<{ x: number; y: number; id: number } | null>(null);
  const itemsRef = useRef<PhotoItem[]>([]);
  useEffect(() => {
    itemsRef.current = items;
  }, [items]);
  const toastTimer = useRef<number | undefined>(undefined);
  const mounted = useRef(true);

  const noticeTimer = useRef<number | undefined>(undefined);
  const say = useCallback((msg: string) => {
    setNotice(msg);
    window.clearTimeout(noticeTimer.current);
    noticeTimer.current = window.setTimeout(() => setNotice(null), 4500);
  }, []);
  const showToast = useCallback((msg: string, undo?: UndoSnap) => {
    setToast({ msg, undo });
    window.clearTimeout(toastTimer.current);
    toastTimer.current = window.setTimeout(() => setToast(null), 6000);
  }, []);

  /* ---------- persistence ---------- */
  const persist = useCallback(async (item: PhotoItem) => {
    try {
      await dbUpsertItem(item);
    } catch {
      /* desktop dev / unavailable DB: in-memory only */
    }
  }, []);

  const loadPreviews = useCallback(async (list: PhotoItem[]) => {
    const paths = [...new Set(list.map((i) => i.thumbnailPath).filter(Boolean))];
    if (!paths.length) return;
    try {
      const { previews } = await getPreviews(paths);
      const byPath = new Map(previews.map((p) => [p.path, p.dataUrl]));
      setItems((prev) =>
        prev.map((i) => (byPath.has(i.thumbnailPath) ? { ...i, previewUrl: byPath.get(i.thumbnailPath) } : i)),
      );
    } catch {
      /* previews unavailable (desktop) */
    }
  }, []);

  const applyItems = useCallback(
    (next: PhotoItem[]) => {
      itemsRef.current = next;
      setItems(next);
      void loadPreviews(next);
    },
    [loadPreviews],
  );

  const mutate = useCallback(
    async (id: string, patch: Partial<PhotoItem>, opts?: { toast?: string; undoable?: boolean }) => {
      const cur = itemsRef.current;
      const prev = cur.find((i) => i.id === id);
      if (!prev) return;
      const patched = { ...prev, ...patch, lastActionAt: Date.now() };
      const next = cur.map((i) => (i.id === id ? patched : i));
      itemsRef.current = next;
      setItems(next);
      void persist(patched);
      if (opts?.toast) showToast(opts.toast, opts?.undoable ? { item: prev } : undefined);
    },
    [persist, showToast],
  );

  /* ---------- derived deck ---------- */
  const pending = useMemo(
    () => items.filter((i) => i.status === "pending").sort((a, b) => a.queuePosition - b.queuePosition),
    [items],
  );
  const current = pending[0];
  const batchItems = useMemo(() => {
    if (!current) return [];
    return items
      .filter((i) => i.shuffleBatchId === current.shuffleBatchId)
      .sort((a, b) => a.queuePosition - b.queuePosition);
  }, [items, current]);
  const poseIndex = current ? batchItems.findIndex((i) => i.id === current.id) + 1 : 0;
  const wishlisted = useMemo(() => items.filter((i) => i.status === "wishlisted"), [items]);
  const rejectedCount = items.filter((i) => i.status === "rejected").length;

  const poseNumberFor = useCallback(
    (item: PhotoItem) => {
      const sorted = items
        .filter((i) => i.shuffleBatchId === item.shuffleBatchId)
        .sort((a, b) => a.queuePosition - b.queuePosition);
      return sorted.findIndex((i) => i.id === item.id) + 1 || item.queuePosition + 1;
    },
    [items],
  );

  /* ---------- import / shares ---------- */
  const addStoredItems = useCallback(
    async (stored: { id: string; sourceType: PhotoItem["sourceType"]; sourceId: string; imagePath: string; thumbnailPath: string; aspectRatio: number; duplicate?: boolean }[], sourceLabel: string) => {
      let added = 0;
      let dups = 0;
      const cur = itemsRef.current;
      const byId = new Map(cur.map((i) => [i.id, i]));
      const batchId =
        cur.filter((i) => i.status === "pending").sort((a, b) => b.queuePosition - a.queuePosition)[0]
          ?.shuffleBatchId ?? String(Date.now());
      let nextPos =
        cur.filter((i) => i.shuffleBatchId === batchId).reduce((m, i) => Math.max(m, i.queuePosition), -1) + 1;
      const next = [...cur];
      const now = Date.now();
      const addedItems: PhotoItem[] = [];
      for (const s of stored) {
        if (byId.has(s.id) || s.duplicate) { dups++; continue; }
        const item: PhotoItem = {
          id: s.id, sourceType: s.sourceType, sourceId: s.sourceId,
          imagePath: s.imagePath, thumbnailPath: s.thumbnailPath,
          aspectRatio: s.aspectRatio || 1, status: "pending",
          importedAt: now + added, lastActionAt: now + added,
          shuffleBatchId: batchId, queuePosition: nextPos++,
        };
        next.push(item); byId.set(s.id, item); added++; addedItems.push(item);
      }
      itemsRef.current = next;
      setItems(next);
      for (const it of addedItems) void persist(it);
      if (addedItems.length) void loadPreviews(next);
      if (added > 0) say(`Imported ${added} photo${added === 1 ? "" : "s"}${sourceLabel}${dups ? ` · ${dups} already in library` : ""}`);
      else if (dups > 0) say(`All ${dups} selected photo${dups === 1 ? "" : "s"} already in your library`);
      return added;
    },
    [loadPreviews, persist, say],
  );

  const pollShares = useCallback(async () => {
    try {
      const { shares } = await getPendingShares();
      if (!shares.length) return;
      const images = shares.filter((s) => s.kind === "image");
      const texts = shares.filter((s) => s.kind === "text");
      if (images.length) {
        await addStoredItems(images, " via Sharesheet");
        setTab("feed");
      }
      for (const er of shares.filter((sh) => sh.kind === "error")) {
        if (er.kind === "error") say(`Shared photo could not be read: ${er.message ?? "unknown error"}`);
      }
      for (const t of texts) {
        if (t.kind !== "text") continue;
        if (/https?:\/\//i.test(t.text)) {
          say("Shared link received. Pinterest board import uses the official API/OAuth and arrives in Phase 4 — add the photos locally for now.");
        } else {
          say(`Shared text received: ${t.text.slice(0, 120)}`);
        }
      }
    } catch {
      /* sharesheet unavailable (desktop) */
    }
  }, [addStoredItems, say]);

  const importFromPicker = useCallback(async () => {
    setBusy(true);
    try {
      const res = await pickMultipleImages();
      if (res.cancelled) {
        say("Image pick cancelled");
        return;
      }
      const added = await addStoredItems(res.items, "");
      if (added > 0) setTab("feed");
    } catch (e) {
      say(`Import failed: ${String(e)}`);
    } finally {
      setBusy(false);
    }
  }, [addStoredItems, say]);

  /* ---------- permission / diagnostics / recreate ---------- */
  const refreshPermission = useCallback(async () => {
    try {
      const p = await checkOverlayPermission();
      if (mounted.current) setGranted(p.granted);
      return p.granted;
    } catch {
      return false;
    }
  }, []);

  const refreshDiag = useCallback(async () => {
    try {
      const d = await getLastDiagnostics();
      if (mounted.current) setDiag(d);
      return d;
    } catch {
      return null;
    }
  }, []);

  const recreate = useCallback(
    async (item: PhotoItem) => {
      setBusy(true);
      try {
        let ok = await refreshPermission();
        if (!ok) {
          say("Overlay permission needed — opening Settings. Grant “Display over other apps” for Poise, then tap Recreate again.");
          const p = await requestOverlayPermission();
          setGranted(p.granted);
          ok = p.granted;
          if (!ok) return;
        }
        const batch = itemsRef.current
          .filter((i) => i.shuffleBatchId === item.shuffleBatchId)
          .sort((a, b) => a.queuePosition - b.queuePosition);
        const poseIdx = Math.max(1, batch.findIndex((i) => i.id === item.id) + 1);
        await startOverlaySession(item.imagePath, opacityPct / 100, `Pose ${poseIdx} / ${batch.length || 1}`);
        let d = await refreshDiag();
        for (let i = 0; d && !d.overlayAttached && i < 60; i++) {
          await sleep(50);
          d = await refreshDiag();
        }
        if (!d?.overlayAttached) throw new Error(`Overlay did not attach. ${JSON.stringify(d)}`);
        const cam = await launchStillImageCamera();
        showToast(`Camera open · ${cam.resolvedComponent}`);
        await mutate(item.id, { status: "recreate_selected" });
        void refreshDiag();
      } catch (e) {
        say(`Recreate failed: ${String(e)}`);
      } finally {
        setBusy(false);
      }
    },
    [mutate, opacityPct, refreshDiag, refreshPermission, say, showToast],
  );

  /* ---------- actions ---------- */
  const doReject = useCallback(
    (item: PhotoItem) => void mutate(item.id, { status: "rejected" }, { toast: "Rejected — out of the active feed", undoable: true }),
    [mutate],
  );
  const doWishlist = useCallback(
    (item: PhotoItem) => void mutate(item.id, { status: "wishlisted" }, { toast: "Saved to Wishlist", undoable: true }),
    [mutate],
  );
  const doUndo = useCallback(() => {
    const u = toast?.undo;
    setToast(null);
    if (!u) return;
    const restored = { ...u.item, lastActionAt: Date.now() };
    const nextU = itemsRef.current.map((i) => (i.id === u.item.id ? restored : i));
    itemsRef.current = nextU;
    setItems(nextU);
    void persist(restored);
    showToast("Undone");
  }, [persist, showToast, toast]);

  const newShuffledPass = useCallback(async () => {
    const now = Date.now();
    const batchId = String(now);
    const eligible = itemsRef.current.filter((i) => i.status === "recreated" || i.status === "recreate_selected");
    const shuffled = [...eligible].sort(() => Math.random() - 0.5);
    const next = itemsRef.current.map((i) => {
      const pos = shuffled.findIndex((s) => s.id === i.id);
      return pos >= 0 ? { ...i, status: "pending" as PhotoStatus, shuffleBatchId: batchId, queuePosition: pos, lastActionAt: now } : i;
    });
    itemsRef.current = next;
    setItems(next);
    for (const i of next) if (shuffled.some((s) => s.id === i.id)) void persist(i);
    say(shuffled.length ? `New shuffled pass: ${shuffled.length} pose${shuffled.length === 1 ? "" : "s"}` : "No poses to reshuffle — import more photos");
    if (shuffled.length) setTab("feed");
  }, [items, persist, say]);

  const restoreRejected = useCallback(async () => {
    const now = Date.now();
    const batchId = String(now);
    const rej = itemsRef.current.filter((i) => i.status === "rejected").sort(() => Math.random() - 0.5);
    const next = itemsRef.current.map((i) => {
      const pos = rej.findIndex((s) => s.id === i.id);
      return pos >= 0 ? { ...i, status: "pending" as PhotoStatus, shuffleBatchId: batchId, queuePosition: 1000 + pos, lastActionAt: now } : i;
    });
    itemsRef.current = next;
    setItems(next);
    for (const i of next) if (rej.some((s) => s.id === i.id)) void persist(i);
    say(`Restored ${rej.length} rejected pose${rej.length === 1 ? "" : "s"} to the feed`);
  }, [items, persist, say]);

  const clearLibrary = useCallback(async () => {
    try {
      await dbClearAll();
    } catch {
      /* ignore */
    }
    itemsRef.current = [];
    setItems([]);
    setConfirmClear(false);
    setTab("onboarding");
    say("Local library cleared");
  }, [say]);

  /* ---------- lifecycle ---------- */
  useEffect(() => {
    mounted.current = true;
    (async () => {
      try {
        const state = await dbLoadState();
        if (!mounted.current) return;
        const list = (state.items ?? []).map((i) => ({ ...i }));
        setOpacityPct(Math.round((state.overlayOpacity ?? 0.5) * 100));
        applyItems(list);
        setLoaded(true);
        setTab(list.length ? "feed" : "onboarding");
      } catch {
        if (mounted.current) setLoaded(true);
      }
      void refreshPermission();
      void refreshDiag();
      void pollShares();
    })();
    const onFocus = () => {
      void refreshPermission();
      void refreshDiag();
      void pollShares();
    };
    const onVis = () => {
      if (document.visibilityState === "visible") onFocus();
    };
    window.addEventListener("focus", onFocus);
    document.addEventListener("visibilitychange", onVis);
    // Sharesheet copies finish asynchronously on the native side; a light
    // interval poll catches them even if the copy completes after the
    // resume-focus poll already ran.
    const shareTimer = window.setInterval(() => {
      if (document.visibilityState === "visible") void pollShares();
    }, 3000);
    return () => {
      mounted.current = false;
      window.removeEventListener("focus", onFocus);
      document.removeEventListener("visibilitychange", onVis);
      window.clearInterval(shareTimer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const onOpacity = (pct: number) => {
    setOpacityPct(pct);
    void dbSetOverlayOpacity(pct / 100).catch(() => undefined);
  };

  /* ---------- swipe gestures ---------- */
  const onCardPointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!current || busy) return;
    (e.target as HTMLElement).setPointerCapture?.(e.pointerId);
    dragStart.current = { x: e.clientX, y: e.clientY, id: e.pointerId };
    setDrag({ dx: 0, dy: 0 });
  };
  const onCardPointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const s = dragStart.current;
    if (!s || s.id !== e.pointerId) return;
    setDrag({ dx: e.clientX - s.x, dy: e.clientY - s.y });
  };
  const endCardDrag = (_e: React.PointerEvent<HTMLDivElement>) => {
    const s = dragStart.current;
    dragStart.current = null;
    if (!s || !current || !drag) return;
    const { dx, dy } = drag;
    setDrag(null);
    const TH = 105;
    if (dy < -TH) void recreate(current);
    else if (dx < -TH) doReject(current);
    else if (dx > TH) doWishlist(current);
  };
  const dragProgress = drag ? Math.min(1, Math.max(Math.abs(drag.dx), Math.abs(drag.dy)) / 105) : 0;

  /* ---------- render helpers ---------- */
  const navItems: { tab: Tab; label: string; icon: React.ReactNode }[] = [
    { tab: "feed", label: "Feed", icon: <IconFlameF /> },
    { tab: "wishlist", label: "Wishlist", icon: <IconHeart filled={true} /> },
    { tab: "import", label: "Import", icon: <IconImageF /> },
    { tab: "settings", label: "Settings", icon: <IconPersonF /> },
  ];
  const activeTab: Tab = tab === "detail" ? detailBack : tab;

  const bottomNav = (
    <nav className="bottom-nav" aria-label="Primary">
      {navItems.map((n) => (
        <button
          key={n.tab}
          className={activeTab === n.tab ? "nav-btn active" : "nav-btn"}
          aria-label={n.label}
          aria-current={activeTab === n.tab ? "page" : undefined}
          onClick={() => {
            setTab(n.tab);
            setNotice(null);
          }}
        >
          <span className="nav-icon">{n.icon}</span>
        </button>
      ))}
    </nav>
  );

  const undoToast = toast && (
    <div className="undo-toast" role="status">
      <span>{toast.msg}</span>
      {toast.undo && (
        <button onClick={doUndo} aria-label="Undo">
          <span className="undo-icon"><IconUndo /></span> Undo
        </button>
      )}
    </div>
  );

  /* ================= ONBOARDING ================= */
  if (tab === "onboarding") {
    return (
      <main className="screen onboarding">
        <div className="onboard-top">
          <div className="wordmark">Poise</div>
          <div className="onboard-cards">
            <div className="tilt-card tilt-left">
              <img src={onboardingLeft} alt="Sample pose reference" draggable={false} />
              <div className="tilt-card-label">
                <strong>Pose #1</strong>
                <small>Local import</small>
              </div>
            </div>
            <div className="tilt-card tilt-right">
              <img src={onboardingRight} alt="Sample pose reference" draggable={false} />
              <div className="tilt-card-label">
                <strong>Pose #2</strong>
                <small>Local import</small>
              </div>
            </div>
            <span className="float-badge badge-purple" aria-hidden><IconCamera /></span>
            <span className="float-badge badge-blue" aria-hidden><IconImagePlus /></span>
            <span className="float-badge badge-red" aria-hidden><IconHeart /></span>
          </div>
        </div>

        <div className="onboard-bottom">
          <h1 className="onboard-headline">
            Frame Your
            <br />
            <span className="accent">Perfect</span> Pose
          </h1>
          <p className="onboard-sub">Collect poses you love, then line them up over your camera.</p>

          <button className="cta-pill" onClick={() => void importFromPicker()} disabled={busy || !loaded}>
            <span className="cta-circle"><IconHeart /></span>
            <span className="cta-label">{items.length ? "Add Photos" : "Get Started"}</span>
            <span className="cta-chevrons"><IconChevronsRight /></span>
          </button>
          {notice && <p className="notice">{notice}</p>}
        </div>
      </main>
    );
  }

  /* ================= DETAIL ================= */
  const detailItem = detailId ? items.find((i) => i.id === detailId) : undefined;
  if (tab === "detail" && detailItem) {
    const num = poseNumberFor(detailItem);
    return (
      <main className="screen">
        <header className="detail-header">
          <button className="circle-btn" aria-label="Back" onClick={() => setTab(detailBack)}><IconChevronLeft /></button>
          <div className="detail-title">
            <h1>
              Pose #{num}
              <span className={granted ? "verified-badge ok" : "verified-badge"} title={granted ? "Overlay ready" : "Overlay permission needed"}>
                <IconCheck />
              </span>
            </h1>
            <p>{detailItem.status === "wishlisted" ? "Saved to Wishlist" : `Status · ${detailItem.status}`} · {detailItem.sourceType === "share" ? "Shared to Poise" : "Local import"}</p>
          </div>
          <button className="circle-btn" aria-label="Recreate now" disabled={busy} onClick={() => void recreate(detailItem)}><IconCamera /></button>
        </header>

        <div className="scroll-area">
          <div className="hero-card">
            {detailItem.previewUrl ? <img src={detailItem.previewUrl} alt={`Pose ${num}`} draggable={false} /> : <div className="img-ph" />}
          </div>

          <h2 className="micro-heading">About this pose</h2>
          <p className="body-text">
            Line this reference up over the native camera, lock it once it matches, then shoot with the camera's own shutter — the photo saves to your gallery as usual.
          </p>

          <h2 className="micro-heading">Sources &amp; details</h2>
          <div className="chip-row">
            <span className="chip"><IconImagePlus />{detailItem.sourceType === "share" ? "Shared to Poise" : "Local import"}</span>
            <span className="chip"><IconCrop />Aspect {detailItem.aspectRatio.toFixed(2)} : 1</span>
            <span className="chip"><IconCalendar />Imported {fmtDate(detailItem.importedAt)}</span>
            <span className="chip chip-status"><IconHeart />{detailItem.status}</span>
          </div>

          <div className="action-row detail-actions">
            <button className="pill-btn pill-purple" disabled={busy} onClick={() => void recreate(detailItem)}>Recreate</button>
            <button className="pill-btn" disabled={busy} onClick={() => setMlItem(detailItem)}>ML Match &amp; Level</button>
            <button
              className="pill-btn"
              onClick={() => {
                void mutate(detailItem.id, { status: "recreated" }, { toast: "Marked as recreated" });
                setTab("wishlist");
              }}
            >
              Mark recreated
            </button>
            <button
              className="pill-btn"
              onClick={() => {
                void mutate(detailItem.id, { status: "pending" }, { toast: "Back in the feed deck", undoable: true });
                setTab("feed");
              }}
            >
              Back to feed
            </button>
          </div>
          {notice && <p className="notice">{notice}</p>}
        </div>
        {mlItem && (
          <PoseMatcherModal
            imageUrl={mlItem.previewUrl}
            poseTitle={`Pose #${poseNumberFor(mlItem)}`}
            initialOpacityPct={opacityPct}
            onClose={() => setMlItem(null)}
            onLaunchNativeOverlay={() => {
              const target = mlItem;
              setMlItem(null);
              void recreate(target);
            }}
          />
        )}
        {undoToast}
        {bottomNav}
      </main>
    );
  }

  /* ================= FEED ================= */
  if (tab === "feed") {
    return (
      <main className="screen">
        <header className="feed-header">
          <span className="header-thumb">
            {current?.previewUrl ? <img src={current.previewUrl} alt="" draggable={false} /> : <IconFlame />}
          </span>
          <span className="header-stack">
            <small>Active Deck</small>
            <strong>{pending.length} pose{pending.length === 1 ? "" : "s"} left</strong>
          </span>
          <span className="spacer" />
          <button className="circle-btn" aria-label="Import more photos" onClick={() => setTab("import")}><IconPlus /></button>
        </header>

        {current ? (
          <>
            <div
              className="feed-card-wrap"
              onPointerDown={onCardPointerDown}
              onPointerMove={onCardPointerMove}
              onPointerUp={endCardDrag}
              onPointerCancel={() => { dragStart.current = null; setDrag(null); }}
              style={{ touchAction: "none" }}
            >
              <div
                className="feed-card"
                style={
                  drag
                    ? { transform: `translate3d(${drag.dx}px, ${drag.dy}px, 0) rotate(${drag.dx / 26}deg)` }
                    : undefined
                }
              >
                {current.previewUrl ? (
                  <img src={current.previewUrl} alt={`Pose ${poseIndex}`} draggable={false} />
                ) : (
                  <div className="img-ph" />
                )}
                <div className="card-scrim" />
                <span className="pose-badge">Pose {poseIndex} / {batchItems.length || pending.length}</span>
                <span className="edge-pill" aria-hidden />
                {drag && drag.dx < -24 && (
                  <span className="stamp stamp-reject" style={{ opacity: dragProgress }}>×</span>
                )}
                {drag && drag.dx > 24 && (
                  <span className="stamp stamp-wish" style={{ opacity: dragProgress }}><IconHeart /></span>
                )}
                {drag && drag.dy < -24 && (
                  <span className="stamp stamp-recreate" style={{ opacity: dragProgress }}>Swipe up · Recreate</span>
                )}
                <div className="card-caption">
                  <h2>
                    Pose #{poseIndex}
                    <span className={granted ? "status-dot on" : "status-dot"} title={granted ? "Overlay permission granted" : "Overlay permission not granted"} />
                  </h2>
                  <p>Swipe up to line up</p>
                </div>
              </div>
            </div>

            <div className="action-row-circles">
              <button className="action-circle act-reject" aria-label="Reject pose" onClick={() => doReject(current)}><IconX /></button>
              <button className="action-circle act-recreate" aria-label="Recreate now" disabled={busy} onClick={() => void recreate(current)}><IconCamera /></button>
              <button className="action-circle act-wish" aria-label="Save to Wishlist" onClick={() => doWishlist(current)}><IconHeart /></button>
            </div>
          </>
        ) : (
          <div className="empty-state">
            <span className="empty-icon"><IconFlame /></span>
            <h2>Deck cleared</h2>
            <p>No poses left to review.</p>
            <div className="empty-actions">
              <button className="pill-btn" onClick={() => setTab("wishlist")}>Wishlist ({wishlisted.length})</button>
              <button className="pill-btn pill-purple" disabled={busy} onClick={() => void importFromPicker()}>Import more</button>
              <button className="pill-btn" onClick={() => void newShuffledPass()}>New shuffled pass</button>
            </div>
            {rejectedCount > 0 && (
              <button className="text-btn" onClick={() => { setTab("settings"); }}>Restore rejected in Settings ({rejectedCount})</button>
            )}
          </div>
        )}

        {notice && tab === "feed" && <p className="notice floating-notice">{notice}</p>}
        {undoToast}
        {bottomNav}
      </main>
    );
  }

  /* ================= WISHLIST ================= */
  if (tab === "wishlist") {
    return (
      <main className="screen">
        <header className="detail-header">
          <span className="circle-btn ghost" aria-hidden="true" />
          <div className="detail-title">
            <h1>Wishlist</h1>
            <p>{wishlisted.length} saved pose{wishlisted.length === 1 ? "" : "s"}</p>
          </div>
          <button className="circle-btn" aria-label="Import more photos" onClick={() => setTab("import")}><IconPlus /></button>
        </header>
        <div className="scroll-area">
          {wishlisted.length === 0 ? (
            <div className="empty-state">
              <span className="empty-icon"><IconHeart filled={false} /></span>
              <h2>Nothing saved yet</h2>
              <p>Swipe right or tap ♥ on a pose to save it here.</p>
              <button className="pill-btn pill-purple" onClick={() => setTab("feed")}>Browse the deck</button>
            </div>
          ) : (
            <div className="pose-grid">
              {wishlisted.map((i) => (
                <button
                  key={i.id}
                  className="grid-card"
                  onClick={() => { setDetailId(i.id); setDetailBack("wishlist"); setTab("detail"); }}
                >
                  {i.previewUrl ? <img src={i.previewUrl} alt={`Pose ${poseNumberFor(i)}`} draggable={false} /> : <span className="img-ph" />}
                  <span className="grid-card-label">Pose #{poseNumberFor(i)}</span>
                  <span className="chip chip-green grid-chip">Wishlisted</span>
                </button>
              ))}
            </div>
          )}
        </div>
        {undoToast}
        {bottomNav}
      </main>
    );
  }

  /* ================= IMPORT / LIBRARY ================= */
  if (tab === "import") {
    return (
      <main className="screen">
        <header className="detail-header">
          <span className="circle-btn ghost" aria-hidden="true" />
          <div className="detail-title">
            <h1>Import</h1>
            <p>Local library · {items.length} poses</p>
          </div>
          <button className="circle-btn" aria-label="Refresh diagnostics" onClick={() => void refreshDiag()}><IconRefresh /></button>
        </header>
        <div className="scroll-area">
          <button className="cta-pill cta-small" onClick={() => void importFromPicker()} disabled={busy}>
            <span className="cta-circle"><IconHeart /></span>
            <span className="cta-label">Add Photos</span>
            <span className="cta-chevrons"><IconChevronsRight /></span>
          </button>
          <button className="pinterest-row" onClick={() => setPinterestOpen((v) => !v)}>
            <span>Pinterest board URL</span>
            <span className="chip">Phase 4</span>
          </button>
          {pinterestOpen && (
            <div className="pinterest-panel">
              <p>
                Official Pinterest API/OAuth import arrives in Phase 4 — Poise will never scrape
                Pinterest. Until then, add photos locally or share them to Poise from Gallery.
              </p>
            </div>
          )}
          <h2 className="micro-heading">Library</h2>
          {items.length === 0 ? (
            <p className="body-text muted">No photos yet. Tap “Add Photos” to import from this phone.</p>
          ) : (
            <div className="pose-grid">
              {items.map((i) => (
                <button
                  key={i.id}
                  className="grid-card"
                  onClick={() => { setDetailId(i.id); setDetailBack("import"); setTab("detail"); }}
                >
                  {i.previewUrl ? <img src={i.previewUrl} alt={`Pose ${poseNumberFor(i)}`} draggable={false} /> : <span className="img-ph" />}
                  <span className="grid-card-label">Pose #{poseNumberFor(i)}</span>
                  <span className="chip grid-chip">{i.status}</span>
                </button>
              ))}
            </div>
          )}
          {notice && <p className="notice">{notice}</p>}
        </div>
        {undoToast}
        {bottomNav}
      </main>
    );
  }

  /* ================= SETTINGS ================= */
  return (
    <main className="screen">
      <header className="detail-header">
        <span className="circle-btn ghost" aria-hidden="true" />
        <div className="detail-title">
          <h1>Settings</h1>
          <p>Poise · Gate 0 overlay</p>
        </div>
        <button className="circle-btn" aria-label="Refresh diagnostics" onClick={() => void refreshDiag()}><IconRefresh /></button>
      </header>
      <div className="scroll-area settings-scroll">
        <h2 className="micro-heading">Overlay defaults</h2>
        <div className="setting-row">
          <span>Overlay permission</span>
          <span className={granted ? "chip chip-green" : "chip chip-amber"}>{granted ? "Granted" : "Not granted"}</span>
        </div>
        <p className="body-text muted">Needed so the reference can float over the native camera.</p>
        <button
          className="pill-btn"
          onClick={async () => {
            const p = await requestOverlayPermission().catch(() => null);
            if (p) setGranted(p.granted);
            void refreshPermission();
          }}
        >
          Open overlay settings
        </button>

        <div className="setting-row">
          <span>Default opacity</span>
          <span className="chip">{opacityPct}%</span>
        </div>
        <input
          className="slider"
          type="range"
          min={0}
          max={100}
          value={opacityPct}
          aria-label="Default overlay opacity"
          style={{ background: `linear-gradient(90deg, var(--purple-hi) ${opacityPct}%, #3a3a3e ${opacityPct}%)` }}
          onChange={(e) => onOpacity(Number(e.currentTarget.value))}
        />
        <button className="pill-btn" disabled={busy} onClick={async () => { await stopOverlaySession().catch(() => undefined); say("Overlay session stopped"); }}>
          Stop overlay session
        </button>

        <h2 className="micro-heading">Sources</h2>
        <div className="setting-row">
          <span>Pinterest board</span>
          <span className="chip">Phase 4 · official API</span>
        </div>
        <p className="body-text muted">Paste-board import with OAuth arrives in Phase 4. No scraping, ever.</p>

        <h2 className="micro-heading">Storage</h2>
        <div className="chip-row">
          <span className="chip">{items.length} total</span>
          <span className="chip">{pending.length} pending</span>
          <span className="chip">{wishlisted.length} wishlisted</span>
          <span className="chip">{rejectedCount} rejected</span>
        </div>
        <div className="action-row">
          <button className="pill-btn" onClick={() => void restoreRejected()} disabled={!rejectedCount}>Restore rejected ({rejectedCount})</button>
          <button className="pill-btn pill-danger" onClick={() => (confirmClear ? void clearLibrary() : setConfirmClear(true))}>
            {confirmClear ? "Tap again to confirm clear" : "Clear local library"}
          </button>
        </div>

        <h2 className="micro-heading">About</h2>
        <div className="chip-row">
          <span className="chip">Poise 0.1.0</span>
          <span className="chip">Gate 0A · emulator verified</span>
          <span className="chip chip-amber">Gate 0B · S23 pending</span>
        </div>
        {diag && (
          <pre className="diag">{`overlay: ${diag.overlayAttached ? "attached" : "idle"} · service: ${diag.serviceRunning ? "running" : "stopped"}
window: ${diag.windowWidthPx}×${diag.windowHeightPx} type=${diag.windowTypeName}
flags: ${diag.windowFlagNames || "—"}
alpha: window ${diag.windowAlpha} · image ${diag.imageAlpha}
camera: ${diag.resolvedCameraComponent || "—"}
${diag.lastError ? `last error: ${diag.lastError}` : ""}`}</pre>
        )}
        {notice && <p className="notice">{notice}</p>}
      </div>
      {undoToast}
      {bottomNav}
    </main>
  );
}
