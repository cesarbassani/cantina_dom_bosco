/* Cantina Firenze — funções compartilhadas pelo PDV e pelo app.
   Escrito em JavaScript ES5 para funcionar em navegadores antigos (Android 7). */
var CF = (function () {
  var cfg = window.CANTINA_CONFIG || {};
  var url = String(cfg.SUPABASE_URL || '').replace(/\/+$/, '');
  var key = String(cfg.SUPABASE_KEY || '');
  var configured = url.indexOf('http') === 0 && url.indexOf('SEU-PROJETO') < 0 && key && key.indexOf('SUA-CHAVE') < 0;

  function request(method, path, body, cb) {
    if (!configured) { cb('Configure o arquivo assets/config.js com a URL e a chave do Supabase.'); return; }
    var x = new XMLHttpRequest();
    x.open(method, url + '/rest/v1/' + path, true);
    x.setRequestHeader('apikey', key);
    if (key.indexOf('eyJ') === 0) { x.setRequestHeader('Authorization', 'Bearer ' + key); }
    x.setRequestHeader('Content-Type', 'application/json');
    x.timeout = 15000;
    var finished = false;
    function finish(err, data) { if (!finished) { finished = true; cb(err, data); } }
    x.onreadystatechange = function () {
      if (x.readyState !== 4) { return; }
      var data = null;
      try { data = x.responseText ? JSON.parse(x.responseText) : null; } catch (e) { data = null; }
      if (x.status >= 200 && x.status < 300) { finish(null, data); }
      else if (x.status === 0) { finish('Sem conexão com o servidor.'); }
      else { finish((data && (data.message || data.error)) || ('Erro do servidor (' + x.status + ').')); }
    };
    x.ontimeout = function () { finish('O servidor demorou para responder.'); };
    x.send(body ? JSON.stringify(body) : null);
  }

  function fmt(c) {
    var n = Math.round(Math.abs(c || 0));
    var s = (n / 100).toFixed(2).replace('.', ',').replace(/\B(?=(\d{3})+(?!\d))/g, '.');
    return 'R$ ' + s;
  }
  function fmtSigned(c) { return (c < 0 ? '− ' : '') + fmt(c); }

  function esc(v) {
    return String(v === null || v === undefined ? '' : v)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }

  function norm(t) {
    t = String(t || '').toLowerCase();
    return t.normalize ? t.normalize('NFD').replace(/[̀-ͯ]/g, '') : t;
  }

  function todayISO() {
    var d = new Date();
    d.setHours(0, 0, 0, 0);
    return d.toISOString();
  }

  function hora(iso) {
    var d = new Date(iso);
    var h = d.getHours(), m = d.getMinutes();
    return (h < 10 ? '0' : '') + h + ':' + (m < 10 ? '0' : '') + m;
  }

  var CATS = [['salgados', 'Salgados'], ['lanches', 'Lanches'], ['bebidas', 'Bebidas'], ['doces', 'Doces'], ['refeicoes', 'Refeições']];
  var CAT_NAME = { salgados: 'Salgados', lanches: 'Lanches', bebidas: 'Bebidas', doces: 'Doces', refeicoes: 'Refeições' };
  var TINT = { salgados: '#F1D9B5', lanches: '#EBC9A8', bebidas: '#F4E3CF', doces: '#E8C4AE', refeicoes: '#DFC29A' };
  var ICON = {
    salgados: 'M12 3c3 4 6 7 6 11a6 6 0 0 1-12 0c0-4 3-7 6-11z',
    lanches: 'M4 11a8 6 0 0 1 16 0zM3 14.5h18M5 18h14v.5a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2z',
    bebidas: 'M7 8h10l-1 12H8L7 8zM6 8h12M13 8l1-5h3',
    doces: 'M7 13l1.5 7h7L17 13zM6 13a6 5 0 0 1 12 0zM12 8V5',
    refeicoes: 'M5 12a7 7 0 1 0 14 0a7 7 0 1 0-14 0M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0'
  };
  var FORMA = { carteira: 'Carteira do aluno', dinheiro: 'Dinheiro', pix: 'Pix', cartao: 'Cartão' };
  var STATUS = { novo: 'Recebido pela cantina', preparo: 'Em preparo', pronto: 'Pronto para retirada', entregue: 'Entregue' };

  function icon(path, size) {
    return '<svg aria-hidden="true" width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="' + path + '"></path></svg>';
  }

  function itensTexto(itens) {
    var out = [];
    for (var i = 0; i < (itens || []).length; i++) { out.push(itens[i].quantidade + ' ' + itens[i].nome); }
    return out.join(' · ');
  }

  // Clique em qualquer elemento com data-a="acao" chama handlers[acao](data-id, elemento).
  function delegate(handlers) {
    document.addEventListener('click', function (ev) {
      var el = ev.target;
      while (el && el !== document) {
        if (el.getAttribute && el.getAttribute('data-a')) { break; }
        el = el.parentNode;
      }
      if (!el || el === document) { return; }
      var fn = handlers[el.getAttribute('data-a')];
      if (fn) { fn(el.getAttribute('data-id'), el); }
    });
  }

  var toastTimer = null;
  function toast(msg) {
    var t = document.getElementById('toast');
    if (!t) { return; }
    t.textContent = msg;
    t.className = 'toast show';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.className = 'toast'; }, 4500);
  }

  return {
    configured: configured,
    cfg: cfg,
    get: function (path, cb) { request('GET', path, null, cb); },
    rpc: function (name, args, cb) { request('POST', 'rpc/' + name, args, cb); },
    fmt: fmt, fmtSigned: fmtSigned, esc: esc, norm: norm, todayISO: todayISO, hora: hora,
    CATS: CATS, CAT_NAME: CAT_NAME, TINT: TINT, ICON: ICON, FORMA: FORMA, STATUS: STATUS,
    icon: icon, itensTexto: itensTexto, delegate: delegate, toast: toast
  };
})();
