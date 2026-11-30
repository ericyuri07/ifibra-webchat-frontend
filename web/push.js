/**
 * Ponte entre o app Flutter (web) e as APIs de notificação do navegador.
 * Usado por lib/push/push_web.dart.
 */
(function () {
  let registro = null;
  let promptInstalar = null;
  const temSW = "serviceWorker" in navigator;

  if (temSW) {
    navigator.serviceWorker.register("sw.js").then((r) => (registro = r)).catch((e) => console.warn("[chat] sw", e));
  }
  window.addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); promptInstalar = e; });
  window.addEventListener("appinstalled", () => { promptInstalar = null; });

  function b64ParaUint8(base64) {
    const pad = "=".repeat((4 - (base64.length % 4)) % 4);
    const raw = atob((base64 + pad).replace(/-/g, "+").replace(/_/g, "/"));
    return Uint8Array.from(raw, (c) => c.charCodeAt(0));
  }

  window.ifibraPush = {
    /** "granted" | "denied" | "default" | "unsupported" */
    permissao() {
      return "Notification" in window ? Notification.permission : "unsupported";
    },
    async pedirPermissao() {
      if (!("Notification" in window)) return "unsupported";
      try { return await Notification.requestPermission(); } catch { return "denied"; }
    },
    /** iPhone só recebe push com o chat adicionado à Tela de Início (iOS 16.4+). */
    precisaInstalarNoIOS() {
      const ua = navigator.userAgent;
      const ios = /iPhone|iPad|iPod/i.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
      const instalado = window.matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
      return ios && !instalado;
    },
    podeInstalar() { return !!promptInstalar; },
    async instalar() {
      if (!promptInstalar) return false;
      promptInstalar.prompt();
      const r = await promptInstalar.userChoice.catch(() => null);
      promptInstalar = null;
      return !!r && r.outcome === "accepted";
    },
    /** Inscreve no Web Push e devolve a inscrição em JSON (texto), ou null. */
    async inscrever(vapidPublicKey) {
      if (!vapidPublicKey || !temSW || !("PushManager" in window) || Notification.permission !== "granted") return null;
      try {
        const reg = registro || (await navigator.serviceWorker.ready);
        const sub = (await reg.pushManager.getSubscription()) ||
          (await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: b64ParaUint8(vapidPublicKey) }));
        return JSON.stringify(sub.toJSON());
      } catch (e) {
        console.warn("[chat] push", e);
        return null;
      }
    },
    /** Notificação com a aba aberta em segundo plano (não depende do back-end). */
    notificar(titulo, corpo) {
      if (!("Notification" in window) || Notification.permission !== "granted") return;
      const opts = { body: corpo, icon: "icons/Icon-192.png", tag: "ifibra-chat", renotify: true, data: { url: location.pathname } };
      if (registro) registro.showNotification(titulo, opts).catch(() => {});
      else try { new Notification(titulo, opts); } catch {}
    },
    /** Bipe curto de mensagem nova. */
    bipe() {
      try {
        const ctx = new (window.AudioContext || window.webkitAudioContext)();
        const o = ctx.createOscillator(), g = ctx.createGain();
        o.frequency.value = 880; o.type = "sine";
        g.gain.setValueAtTime(0.0001, ctx.currentTime);
        g.gain.exponentialRampToValueAtTime(0.15, ctx.currentTime + 0.02);
        g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.25);
        o.connect(g).connect(ctx.destination); o.start(); o.stop(ctx.currentTime + 0.3);
      } catch {}
    },
  };
})();
