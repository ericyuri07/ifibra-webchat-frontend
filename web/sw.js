/**
 * Service worker do chat iFibra (web).
 *  - Deixa o chat instalável (PWA).
 *  - Mostra a notificação do Web Push enviada pelo back-end quando o atendente responde.
 * Payload do back-end: { titulo, texto, url? }
 */
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));
// Sem cache próprio: o app precisa estar online para conversar. O handler existe para o navegador oferecer "Instalar".
self.addEventListener("fetch", () => {});

self.addEventListener("push", (e) => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch { d = { texto: e.data && e.data.text() }; }
  e.waitUntil((async () => {
    // Com o chat aberto e visível, o próprio app já mostra a mensagem: não duplica.
    const abas = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    if (abas.some((c) => c.visibilityState === "visible")) return;
    await self.registration.showNotification(d.titulo || "iFibra respondeu", {
      body: d.texto || "Você tem uma nova mensagem no atendimento.",
      icon: "icons/Icon-192.png",
      badge: "icons/Icon-192.png",
      tag: "ifibra-chat",
      renotify: true,
      data: { url: d.url || "./" },
    });
  })());
});

self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const alvo = new URL((e.notification.data && e.notification.data.url) || "./", self.registration.scope).href;
  e.waitUntil(
    self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((abas) => {
      const aba = abas.find((c) => c.url.startsWith(self.registration.scope));
      return aba ? aba.focus() : self.clients.openWindow(alvo);
    })
  );
});
