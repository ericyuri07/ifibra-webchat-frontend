{{flutter_js}}
{{flutter_build_config}}

// Sem o service worker do Flutter: o chat usa o próprio sw.js (notificações e instalação).
_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    document.getElementById("carregando")?.remove();
    await appRunner.runApp();
  },
});
