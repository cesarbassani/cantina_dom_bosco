/* Service worker mínimo: existe só para o navegador permitir "Instalar aplicativo".
   Não guarda nada em cache, então o PDV sempre carrega a versão mais recente do site. */
self.addEventListener('install', function () { self.skipWaiting(); });
self.addEventListener('activate', function (event) { event.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function () {});
