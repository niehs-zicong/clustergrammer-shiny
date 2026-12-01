// cgshiny Shiny output binding (runs in the parent Shiny page).
// Each output is a <div class="cgshiny-output"> containing an <iframe> that
// loads cg.html. Payloads are forwarded with postMessage; events coming back
// from the iframe become Shiny inputs:  input$<outputId>_<event>
(function () {
  'use strict';
  if (window.__cgshiny_binding_loaded) return;
  window.__cgshiny_binding_loaded = true;

  var origin = window.location.origin;

  function iframeOf(el) { return el.querySelector('iframe'); }

  function post(el, msg) {
    var f = iframeOf(el);
    if (!f) return;
    if (el.__cg_ready) {
      f.contentWindow.postMessage(msg, origin);
    } else {
      el.__cg_queue = msg;  // keep only the latest
    }
  }

  // Messages from any cgshiny iframe
  window.addEventListener('message', function (ev) {
    if (ev.origin !== origin) return;
    var m = ev.data || {};
    if (typeof m.type !== 'string' || m.type.indexOf('cgshiny-') !== 0) return;

    var els = document.querySelectorAll('.cgshiny-output');
    var el = null;
    for (var i = 0; i < els.length; i++) {
      var f = iframeOf(els[i]);
      if (f && f.contentWindow === ev.source) { el = els[i]; break; }
    }
    if (!el) return;

    if (m.type === 'cgshiny-ready') {
      el.__cg_ready = true;
      if (el.__cg_queue) {
        iframeOf(el).contentWindow.postMessage(el.__cg_queue, origin);
        el.__cg_queue = null;
      }
    } else if (m.type === 'cgshiny-event' && window.Shiny && Shiny.setInputValue) {
      Shiny.setInputValue(el.id + '_' + m.event, m.data, {priority: 'event'});
    }
  });

  var binding = new Shiny.OutputBinding();
  $.extend(binding, {
    find: function (scope) { return $(scope).find('.cgshiny-output'); },
    renderValue: function (el, data) {
      if (data === null || data === undefined) {
        post(el, {type: 'cgshiny-clear', message: ''});
        return;
      }
      if (data.message) {
        post(el, {type: 'cgshiny-clear', message: data.message});
        return;
      }
      // data.payload is a JSON string built in R (avoids Shiny re-serialisation)
      post(el, {type: 'cgshiny-render', payload: JSON.parse(data.payload)});
    },
    renderError: function (el, err) {
      post(el, {type: 'cgshiny-clear', message: 'Error: ' + err.message});
    },
    clearError: function (el) {}
  });
  Shiny.outputBindings.register(binding, 'cgshiny.clustergrammer');
})();
